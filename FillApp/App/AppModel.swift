import Foundation
import Observation

/// Wall clock, shifted for UI tests and pinned while seeding their logs.
@MainActor private final class AppClock {
    private let offset: TimeInterval
    var pinned: Date?
    var now: Date { pinned ?? Date().addingTimeInterval(offset) }

    init(start: Date?) {
        offset = start?.timeIntervalSinceNow ?? 0
    }
}

@MainActor @Observable final class AppModel {
    enum Phase {
        case onboarding, ready, failed
    }

    enum NotificationState {
        case allowed, notAsked, denied
    }

    /// One instance, so notification actions work when iOS launches the app in the background.
    static let shared = AppModel()

    private(set) var phase = Phase.onboarding
    private(set) var today: TodaySnapshot?
    private(set) var profile = ProfileDraft()
    private(set) var notifications = NotificationState.allowed
    var errorMessage: String?

    @ObservationIgnored var options: LaunchOptions
    @ObservationIgnored private let clock: AppClock
    @ObservationIgnored private let scheduler: NotificationScheduler
    @ObservationIgnored private var store: HydrationStore?
    @ObservationIgnored private var rescheduling: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    init(options: LaunchOptions = .current, center: any NotificationCenterClient = LiveNotificationCenter()) {
        self.options = options
        clock = AppClock(start: options.now)
        scheduler = NotificationScheduler(center: center)
    }

    func start() {
        guard store == nil else { return }
        do {
            let opened = try openStore()
            let isOnboarded = try opened.hasCompletedOnboarding
            profile = try opened.profile()
            today = try isOnboarded ? opened.today() : nil
            phase = isOnboarded ? .ready : .onboarding
            opened.afterChange = { [weak self] in self?.storeDidChange() }
            store = opened
        } catch {
            phase = .failed
        }
    }

    func retry() {
        start()
    }

    func refresh() async {
        notifications = switch await scheduler.authorizationStatus() {
        case .denied: .denied
        case .notDetermined: .notAsked
        default: .allowed
        }
        // The store may have been locked when iOS started the app in the background.
        start()
        guard store != nil else { return }
        storeDidChange()
        startRefreshing()
        await rescheduling?.value
    }

    func stopRefreshing() {
        ticker?.cancel()
        ticker = nil
    }

    func log(_ amount: LogAmount, source: LogSource = .app) {
        write { _ = try $0.log(amount, source: source) }
    }

    func undoLast() {
        write { try $0.undoLast() }
    }

    func tapSlot(_ index: Int) {
        write { try $0.tapSlot(index) }
    }

    func setModifier(_ modifier: Modifier, on isOn: Bool) {
        write { try $0.setModifier(modifier, on: isOn) }
    }

    func dismissCheckIn() {
        write { try $0.dismissCheckIn() }
    }

    func muteTwoHours() {
        write { _ = try $0.muteTwoHours() }
    }

    func save(_ draft: ProfileDraft) -> Bool {
        write { try $0.save(draft) }
    }

    func requestNotifications() async -> Bool {
        var granted = false
        do {
            granted = try await scheduler.requestAuthorization()
        } catch {
            errorMessage = "Couldn't ask for notification permission."
        }
        await refresh()
        return granted
    }

    func handleAction(_ identifier: String) async {
        let isLog = identifier == NotificationScheduler.logFullID
        guard isLog || identifier == NotificationScheduler.muteID else { return }
        start()
        if isLog {
            log(.full, source: .notification)
        } else {
            muteTwoHours()
        }
        await rescheduling?.value
    }

    private func openStore() throws -> HydrationStore {
        if options.storeFails { throw StoreError.unavailable }
        let clock = self.clock
        let zone = options.timeZone
        let opened = HydrationStore(
            container: try StoreContainer.make(inMemory: options.inMemory),
            calendar: {
                var calendar = Calendar.current
                if let zone { calendar.timeZone = zone }
                return calendar
            },
            now: { clock.now }
        )
        if options.onboarded { try opened.save(ProfileDraft()) }
        let base = clock.now
        defer { clock.pinned = nil }
        for minutes in options.logMinutesAgo.sorted(by: >) {
            clock.pinned = base.addingTimeInterval(-Double(minutes) * 60)
            _ = try opened.log(.full, source: .app)
        }
        return opened
    }

    /// A failed write leaves the old snapshot in place.
    @discardableResult
    private func write(_ change: (HydrationStore) throws -> Void) -> Bool {
        do {
            guard let store else { throw StoreError.unavailable }
            try change(store)
            return true
        } catch {
            errorMessage = Self.message(for: error)
            return false
        }
    }

    private func storeDidChange() {
        let known = Set(today?.drinks.map(\.id) ?? [])
        // Replan first so the snapshot shows the new next nudge.
        replan()
        reload()
        if today?.drinks.contains(where: { !known.contains($0.id) }) == true {
            scheduler.clearDelivered()
        }
    }

    private func reload() {
        guard let store else { return }
        do {
            let isOnboarded = try store.hasCompletedOnboarding
            let draft = try store.profile()
            today = try isOnboarded ? store.today() : nil
            profile = draft
            phase = isOnboarded ? .ready : .onboarding
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    private func replan() {
        guard let store else { return }
        let failureText = "Couldn't update your reminders."
        do {
            guard try store.hasCompletedOnboarding else { return }
            // Submitted synchronously, so schedules queue in the order of the writes.
            let applied = scheduler.submit(try store.replan())
            rescheduling = Task {
                if await applied.value != nil { errorMessage = failureText }
            }
        } catch {
            errorMessage = failureText
        }
    }

    /// Wakes on each whole minute, which includes the day rollover.
    private func startRefreshing() {
        stopRefreshing()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let time = self?.clock.now.timeIntervalSince1970 else { return }
                try? await Task.sleep(for: .seconds(60.05 - time.truncatingRemainder(dividingBy: 60)))
                if Task.isCancelled { return }
                self?.tick()
            }
        }
    }

    private func tick() {
        let day = today?.window.dayKey
        reload()
        if today?.window.dayKey != day { storeDidChange() }
    }

    private static func message(for error: any Error) -> String {
        switch error as? StoreError {
        case .invalid(let field, let reason):
            "Check \(field): \(reason)"
        case .saveFailed:
            "Couldn't save. Your earlier data is unchanged."
        case .unavailable, nil:
            "Fill can't reach its data right now."
        }
    }
}
