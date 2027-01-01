import Foundation
import HealthKit
import Testing
@testable import Fill

/// Keeps samples the way HealthKit does: one per sync identifier, replaced only by a higher version.
@MainActor final class FakeHealth: HealthClient {
    struct Failure: Error {}

    var isAvailable = true
    var canWrite = true
    var authorizationError: (any Error)?
    var failsNextSave = false
    var hidesReads = false
    var holdsNextRead = false
    var stored: [UUID: HealthSample] = [:]
    var saves: [[HealthSample]] = []
    var deletes: [[UUID]] = []
    private var held: CheckedContinuation<Void, Never>?
    var isHolding: Bool { held != nil }

    func release() {
        held?.resume()
        held = nil
    }

    func requestAuthorization() async throws {
        if let authorizationError { throw authorizationError }
    }

    func samples(since: Date) async throws -> [HealthSample] {
        if holdsNextRead {
            holdsNextRead = false
            await withCheckedContinuation { held = $0 }
        }
        return hidesReads ? [] : stored.values.filter { $0.date >= since }
    }

    func save(_ samples: [HealthSample]) async throws {
        if failsNextSave {
            failsNextSave = false
            throw Failure()
        }
        saves.append(samples)
        for sample in samples where sample.version > (stored[sample.id]?.version ?? Int.min) {
            stored[sample.id] = sample
        }
    }

    func delete(_ ids: [UUID]) async throws {
        deletes.append(ids)
        for id in ids { stored[id] = nil }
    }
}

@MainActor struct HealthMirrorTests {
    private let client = FakeHealth()
    private let defaults = UserDefaults(suiteName: "HealthMirrorTests-\(UUID().uuidString)") ?? .standard
    private let start = Date(timeIntervalSince1970: 1_781_524_800)

    private func drink(_ id: UUID = UUID(), ounces: Double = 24, after: TimeInterval = 60) -> LoggedDrink {
        LoggedDrink(id: id, timestamp: start.addingTimeInterval(after), bottles: 1, ounces: ounces, source: .app)
    }

    private func enabledMirror() async -> HealthMirror {
        let mirror = HealthMirror(client: client, defaults: defaults)
        await mirror.setEnabled(true)
        return mirror
    }

    private func send(_ drinks: [LoggedDrink], to mirror: HealthMirror) async {
        mirror.submit(drinks, since: start)
        await mirror.settle()
    }

    @Test func offDoesNothing() async {
        let mirror = HealthMirror(client: client, defaults: defaults)
        await send([drink()], to: mirror)
        #expect(mirror.state == .off)
        #expect(client.saves.isEmpty)
    }

    @Test func enablingCallsBackAndIsRemembered() async {
        let mirror = HealthMirror(client: client, defaults: defaults)
        var calls = 0
        mirror.onEnable = { calls += 1 }
        await mirror.setEnabled(true)
        #expect(calls == 1)
        #expect(HealthMirror(client: client, defaults: defaults).state == .active)
    }

    @Test func addsEditsAndDeletesWithoutDuplicates() async throws {
        let mirror = await enabledMirror()
        let id = UUID()
        await send([drink(id)], to: mirror)
        let added = try #require(client.stored[id])
        #expect(added.ounces == 24)
        #expect(added.date == start.addingTimeInterval(60))

        await send([drink(id)], to: mirror)
        #expect(client.saves.count == 1)
        #expect(client.deletes.isEmpty)

        await send([drink(id, ounces: 12)], to: mirror)
        let edited = try #require(client.stored[id])
        #expect(edited.ounces == 12)
        #expect(edited.version > added.version)

        await send([], to: mirror)
        #expect(client.stored.isEmpty)
        #expect(client.deletes == [[id]])
    }

    @Test func keepsWaterSavedByAnEarlierInstall() async {
        let old = HealthSample(id: UUID(), ounces: 24, date: start.addingTimeInterval(30), version: 1)
        client.stored[old.id] = old
        let mirror = await enabledMirror()
        let added = drink()
        await send([added], to: mirror)
        #expect(Set(client.stored.keys) == [old.id, added.id])
        await send([], to: mirror)
        #expect(Set(client.stored.keys) == [old.id])
    }

    @Test func deletesADrinkUndoneAfterARelaunch() async {
        let added = drink()
        await send([added], to: await enabledMirror())
        await send([], to: HealthMirror(client: client, defaults: defaults))
        #expect(client.stored.isEmpty)
    }

    @Test func leavesSamplesBeforeTheRangeAlone() async {
        let mirror = await enabledMirror()
        let old = HealthSample(id: UUID(), ounces: 8, date: start.addingTimeInterval(-60), version: 1)
        client.stored[old.id] = old
        await send([], to: mirror)
        #expect(client.stored[old.id] == old)
    }

    @Test func unreadableSamplesAreNotDuplicated() async {
        let mirror = await enabledMirror()
        client.hidesReads = true
        let id = UUID()
        await send([drink(id)], to: mirror)
        await send([drink(id, ounces: 12)], to: mirror)
        #expect(client.stored.count == 1)
        #expect(client.stored[id]?.ounces == 12)
    }

    @Test func deniedWritesNothingThenRecovers() async {
        client.canWrite = false
        let mirror = await enabledMirror()
        await send([drink()], to: mirror)
        #expect(mirror.state == .denied)
        #expect(client.saves.isEmpty)
        client.canWrite = true
        await send([drink()], to: mirror)
        #expect(mirror.state == .active)
        #expect(client.stored.count == 1)
    }

    @Test func missingEntitlementIsUnavailable() async {
        client.authorizationError = NSError(
            domain: HKError.errorDomain,
            code: HKError.Code.errorAuthorizationDenied.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "Missing com.apple.developer.healthkit entitlement."]
        )
        let mirror = await enabledMirror()
        #expect(mirror.state == .unavailable)
        #expect(!mirror.isEnabled)
    }

    @Test func noHealthDataIsUnavailable() async {
        client.isAvailable = false
        let mirror = await enabledMirror()
        #expect(mirror.state == .unavailable)
        #expect(!mirror.isEnabled)
    }

    @Test func failedSaveRetriesOnNextSubmit() async {
        let mirror = await enabledMirror()
        client.failsNextSave = true
        let drinks = [drink()]
        await send(drinks, to: mirror)
        #expect(mirror.state == .failed)
        await send(drinks, to: mirror)
        #expect(mirror.state == .active)
        #expect(client.stored.count == 1)
    }

    @Test func newestSubmitWins() async {
        let mirror = await enabledMirror()
        let (first, second, third) = (drink(), drink(), drink())
        client.holdsNextRead = true
        mirror.submit([first], since: start)
        while !client.isHolding { await Task.yield() }
        mirror.submit([second], since: start)
        mirror.submit([third], since: start)
        client.release()
        await mirror.settle()
        #expect(Set(client.stored.keys) == [third.id])
        #expect(!client.saves.joined().contains { $0.id == second.id })
    }

    @Test func turningOffKeepsExistingData() async {
        let mirror = await enabledMirror()
        await send([drink()], to: mirror)
        await mirror.setEnabled(false)
        await send([], to: mirror)
        #expect(mirror.state == .off)
        #expect(client.stored.count == 1)
    }
}
