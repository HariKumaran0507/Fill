import Foundation
import HealthKit
import Observation

/// One of Fill's own water samples. `id` is the drink's id, kept as the HealthKit sync identifier.
struct HealthSample: Equatable, Sendable {
    let id: UUID
    let ounces: Double
    let date: Date
    let version: Int
}

/// The parts of HKHealthStore that Fill uses, so tests can fake them.
@MainActor protocol HealthClient {
    var isAvailable: Bool { get }
    var canWrite: Bool { get }
    func requestAuthorization() async throws
    /// Only samples this app saved.
    func samples(since: Date) async throws -> [HealthSample]
    /// HealthKit replaces a sample with the same id when the version is higher, and ignores it otherwise.
    func save(_ samples: [HealthSample]) async throws
    func delete(_ ids: [UUID]) async throws
}

/// Completion handlers are `@Sendable` so they do not inherit the main actor: HealthKit calls them elsewhere.
struct LiveHealthClient: HealthClient {
    private let store = HKHealthStore()

    private var water: HKQuantityType { HKQuantityType(.dietaryWater) }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    var canWrite: Bool { store.authorizationStatus(for: water) == .sharingAuthorized }

    func requestAuthorization() async throws {
        try await finish { done in
            store.requestAuthorization(toShare: [water], read: [water], completion: done)
        }
    }

    func samples(since: Date) async throws -> [HealthSample] {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: since, end: nil, options: .strictStartDate),
            HKQuery.predicateForObjects(from: HKSource.default())
        ])
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: water,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { @Sendable _, found, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (found ?? []).compactMap(Self.value))
                }
            }
            store.execute(query)
        }
    }

    func save(_ samples: [HealthSample]) async throws {
        let objects = samples.map { sample in
            HKQuantitySample(
                type: water,
                quantity: HKQuantity(unit: .fluidOunceUS(), doubleValue: sample.ounces),
                start: sample.date,
                end: sample.date,
                metadata: [
                    HKMetadataKeySyncIdentifier: sample.id.uuidString,
                    HKMetadataKeySyncVersion: sample.version
                ]
            )
        }
        try await finish { done in
            store.save(objects, withCompletion: done)
        }
    }

    func delete(_ ids: [UUID]) async throws {
        let predicate = HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeySyncIdentifier,
            allowedValues: ids.map(\.uuidString)
        )
        try await finish { done in
            store.deleteObjects(of: water, predicate: predicate) { @Sendable success, _, error in
                done(success, error)
            }
        }
    }

    private func finish(_ start: (@escaping @Sendable (Bool, (any Error)?) -> Void) -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            start { @Sendable success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error ?? HKError(.errorHealthDataUnavailable))
                }
            }
        }
    }

    private nonisolated static func value(_ sample: HKSample) -> HealthSample? {
        guard let quantity = sample as? HKQuantitySample,
              let text = sample.metadata?[HKMetadataKeySyncIdentifier] as? String,
              let id = UUID(uuidString: text) else { return nil }
        return HealthSample(
            id: id,
            ounces: quantity.quantity.doubleValue(for: .fluidOunceUS()),
            date: sample.startDate,
            version: (sample.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.intValue ?? 0
        )
    }
}

/// Sends the water logged in Fill to Apple Health. Nothing is ever read from other apps.
@MainActor @Observable final class HealthMirror {
    enum State {
        case off, active, denied, unavailable, failed
    }

    private static let key = "healthMirrorEnabled"
    private static let sentKey = "healthMirrorSent"

    private(set) var state = State.off
    /// The user's choice; stays on while permission is missing so a later submit can succeed.
    private(set) var isEnabled = false
    private(set) var isRequesting = false
    @ObservationIgnored var onEnable: (() -> Void)?
    @ObservationIgnored private let client: any HealthClient
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var next: (drinks: [LoggedDrink], since: Date)?
    @ObservationIgnored private var worker: Task<Void, Never>?
    /// HealthKit ignores a save whose version is not higher.
    @ObservationIgnored private var lastVersion = 0

    init(client: any HealthClient = LiveHealthClient(), defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        guard client.isAvailable else {
            state = .unavailable
            return
        }
        isEnabled = defaults.bool(forKey: Self.key)
        if isEnabled { state = client.canWrite ? .active : .denied }
    }

    func setEnabled(_ isOn: Bool) async {
        guard isOn else {
            defaults.set(false, forKey: Self.key)
            isEnabled = false
            next = nil
            state = client.isAvailable ? .off : .unavailable
            return
        }
        guard !isRequesting else { return }
        guard client.isAvailable else {
            state = .unavailable
            return
        }
        isRequesting = true
        defer { isRequesting = false }
        do {
            try await client.requestAuthorization()
        } catch {
            state = Self.isMissingEntitlement(error) ? .unavailable : .failed
            return
        }
        defaults.set(true, forKey: Self.key)
        isEnabled = true
        state = client.canWrite ? .active : .denied
        onEnable?()
    }

    /// Queues the drinks at once, replacing any not yet sent.
    func submit(_ drinks: [LoggedDrink], since: Date) {
        guard isEnabled else { return }
        next = (drinks, since)
        if worker == nil { worker = Task { await drain() } }
    }

    /// Returns when nothing is left to send.
    func settle() async {
        await worker?.value
    }

    private func drain() async {
        while let job = next {
            next = nil
            let result = await sync(job.drinks, since: job.since)
            if isEnabled { state = result }
        }
        worker = nil
    }

    private func sync(_ drinks: [LoggedDrink], since: Date) async -> State {
        guard client.canWrite else { return .denied }
        do {
            let found = try await client.samples(since: since)
            let existing = Dictionary(found.map { ($0.id, $0) }) { first, second in
                first.version > second.version ? first : second
            }
            let wanted = drinks.filter { $0.timestamp >= since }
            // Only drinks this install sent: after a reinstall, Health still holds water saved by the old one.
            let sent = (defaults.stringArray(forKey: Self.sentKey) ?? []).compactMap(UUID.init(uuidString:))
            let gone = Set(sent).intersection(existing.keys).subtracting(wanted.map(\.id))
            // Time based, so it still rises if an earlier sample could not be read back.
            let now = max(Int(Date().timeIntervalSince1970 * 1000), lastVersion + 1)
            let changed = wanted.compactMap { drink -> HealthSample? in
                let old = existing[drink.id]
                // Unit conversion can move the last digits.
                if let old, abs(old.ounces - drink.ounces) < 0.001 { return nil }
                let version = max(now, (old?.version ?? 0) + 1)
                return HealthSample(id: drink.id, ounces: drink.ounces, date: drink.timestamp, version: version)
            }
            // The switch may have been turned off during the read.
            guard isEnabled else { return .off }
            if !gone.isEmpty { try await client.delete(Array(gone)) }
            // Before the save, so a drink that Health holds is never missing from the list.
            defaults.set(wanted.map(\.id.uuidString), forKey: Self.sentKey)
            lastVersion = max(now, changed.map(\.version).max() ?? 0)
            if !changed.isEmpty { try await client.save(changed) }
            return .active
        } catch {
            if Self.isMissingEntitlement(error) { return .unavailable }
            return client.canWrite ? .failed : .denied
        }
    }

    /// Sideloading can strip the entitlement. A user's refusal never throws from the permission request.
    private static func isMissingEntitlement(_ error: any Error) -> Bool {
        error.localizedDescription.contains("entitlement")
            || (error as? HKError)?.code == .errorAuthorizationDenied
    }
}
