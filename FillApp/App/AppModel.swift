import FillCore
import Foundation
import Observation
import Security
import UserNotifications
import WidgetKit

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
    private(set) var week: WeekSummary?
    private(set) var profile = ProfileDraft()
    private(set) var notifications = NotificationState.allowed
    private(set) var failureCode: String?
    /// Why the widgets cannot get the progress; nil when they can.
    private(set) var widgetFailure: OSStatus?
    var errorMessage: String?
    var tab = AppTab.today

    let health: HealthMirror
    let alarms: AlarmScheduler

    @ObservationIgnored var options: LaunchOptions
    @ObservationIgnored private let clock: AppClock
    @ObservationIgnored private let scheduler: NotificationScheduler
    @ObservationIgnored private let reloadWidgets: @MainActor () -> Void
    @ObservationIgnored private let shareSummary: @MainActor ([WidgetState]?) -> OSStatus
    @ObservationIgnored private let liveActivity: LiveActivityController
    @ObservationIgnored private var store: HydrationStore?
    @ObservationIgnored private var activitySync: Task<Void, Never>?
    @ObservationIgnored private var rescheduling: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    init(
        options: LaunchOptions = .current,
        center: any NotificationCenterClient = LiveNotificationCenter(),
        reloadWidgets: @escaping @MainActor () -> Void = { WidgetCenter.shared.reloadAllTimelines() },
        shareSummary: @escaping @MainActor ([WidgetState]?) -> OSStatus = {
            StoreContainer.isShared ? errSecSuccess : SharedSummary.save($0)
        },
        activities: any LiveActivityClient = SystemActivityClient(),
        health: HealthMirror = HealthMirror(),
        alarms: AlarmScheduler = AlarmScheduler()
    ) {
        self.options = options
        self.reloadWidgets = reloadWidgets
        self.shareSummary = shareSummary
        clock = AppClock(start: options.now)
        scheduler = NotificationScheduler(center: center, alarms: alarms)
        liveActivity = LiveActivityController(client: activities)
        self.health = health
        self.alarms = alarms
        health.onEnable = { [weak self] in self?.submitHealth() }
        alarms.onChange = { [weak self] in self?.storeDidChange() }
    }

    func start() {
        guard store == nil else { return }
        do {
            let opened = try openStore()
            let isOnboarded = try opened.hasCompletedOnboarding
            profile = try opened.profile()
            today = try isOnboarded ? opened.today() : nil
            week = try isOnboarded ? opened.week() : nil
            phase = isOnboarded ? .ready : .onboarding
            opened.afterChange = { [weak self] in self?.storeDidChange() }
            store = opened
        } catch {
            if case .cannotOpen(let code) = error as? StoreError { failureCode = code } else { failureCode = nil }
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
        if let shown = options.notifications { notifications = shown }
        // The store may have been locked when iOS started the app in the background.
        start()
        guard store != nil else { return }
        storeDidChange()
        startRefreshing()
        await rescheduling?.value
        await activitySync?.value
    }

    func stopRefreshing() {
        ticker?.cancel()
        ticker = nil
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
        // A tap on the notification itself opens Today.
        if identifier == UNNotificationDefaultActionIdentifier {
            tab = .today
            return
        }
        let isLog = identifier == NotificationScheduler.logFullID
        guard isLog || identifier == NotificationScheduler.muteID else { return }
        start()
        if isLog {
            log(.full, source: .notification)
        } else {
            muteTwoHours()
        }
        await rescheduling?.value
        await activitySync?.value
    }

    /// For App Intents: throws when nothing was logged, and returns once the nudges are replanned and the
    /// Live Activity is updated. A debounced tap is success.
    func logFromIntent(_ amount: LogAmount, source: LogSource) async throws {
        try await writeFromIntent { _ = try $0.log(amount, source: source) }
        // A debounced tap changes nothing in the store, but the alarm was answered.
        if source == .alarm { alarms.stopRinging() }
    }

    /// A log that is already gone is success. A late tap on a lingering Undo button deletes nothing.
    func undoFromIntent(logID: UUID) async throws {
        try await writeFromIntent { store in
            let drink = try store.recentDrinks(days: 2).first { $0.id == logID }
            guard let drink,
                  clock.now.timeIntervalSince(drink.timestamp) <= LiveActivityController.lateUndoLimit
            else {
                syncActivity()
                return
            }
            _ = try store.undo(logID: logID)
        }
    }

    private func writeFromIntent(_ change: (HydrationStore) throws -> Void) async throws {
        start()
        // Before setup there is no bottle size to log.
        guard let store, phase == .ready else { throw StoreError.unavailable }
        try change(store)
        await rescheduling?.value
        await activitySync?.value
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
        let added = today?.drinks.first { !known.contains($0.id) }
        if added != nil {
            scheduler.clearDelivered()
        }
        // A lower target can also reach the goal.
        if added != nil || today?.pace.status == .goalMet { alarms.stopRinging() }
        shareWithWidgets()
        reloadWidgets()
        // iOS does not let a notification action start a Live Activity, so it must not end one to restart it.
        syncActivity(mayRestart: added.map { $0.source != .notification } ?? false)
        submitHealth()
    }

    private func syncActivity(mayRestart: Bool = false) {
        guard store != nil else { return }
        let now = clock.now
        let state = today.map { FillActivityAttributes.ContentState($0, now: now) }
        let morning = today.map { FillActivityAttributes.ContentState(morningAfter: $0, now: now) }
        activitySync = liveActivity.submit(state, morning: morning, mayRestart: mayRestart, now: now)
    }

    private func shareWithWidgets() {
        // A failed read keeps the last summary; `reload` has already reported it.
        guard let store else { return }
        do {
            let status = shareSummary(try store.widgetEntries(throughTomorrow: true))
            widgetFailure = status == errSecSuccess ? nil : status
        } catch {
            return
        }
    }

    private func submitHealth() {
        guard let store, phase == .ready else { return }
        do {
            health.submit(try store.recentDrinks(days: 7), since: try store.recentStart(days: 7))
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    private func reload() {
        guard let store else { return }
        do {
            let isOnboarded = try store.hasCompletedOnboarding
            let draft = try store.profile()
            today = try isOnboarded ? store.today() : nil
            week = try isOnboarded ? store.week() : nil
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
        if today?.window.dayKey != day {
            storeDidChange()
        } else {
            // Ends the Live Activity when the cutoff passes with the app open.
            syncActivity()
        }
    }
}

// MARK: - Changes made in the app

extension AppModel {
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
        if write({ _ = try $0.muteTwoHours() }) { alarms.stopRinging() }
    }

    func save(_ draft: ProfileDraft) -> Bool {
        write { try $0.save(draft) }
    }
}

extension AppModel {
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
        let base = clock.now
        defer { clock.pinned = nil }
        if options.drankYesterday {
            clock.pinned = base.addingTimeInterval(-86_400)
            try opened.setModifier(.drinkingToday, on: true)
        }
        // Saving starts today, which copies yesterday's alcohol.
        clock.pinned = base
        if options.onboarded { try opened.save(ProfileDraft()) }
        for minutes in options.logMinutesAgo.sorted(by: >) {
            clock.pinned = base.addingTimeInterval(-Double(minutes) * 60)
            _ = try opened.log(.full, source: .app)
        }
        clock.pinned = base
        if options.isMuted { _ = try opened.muteTwoHours() }
        return opened
    }

    private static func message(for error: any Error) -> String {
        switch error as? StoreError {
        case .invalid(let field, let reason):
            "Check \(field): \(reason)"
        case .saveFailed:
            "Couldn't save. Your earlier data is unchanged."
        case .unavailable, .cannotOpen, nil:
            "Fill can't reach its data right now."
        }
    }
}

extension FillActivityAttributes.ContentState {
    /// The next day to start: today if it waits for wake, otherwise tomorrow.
    init(morningAfter today: TodaySnapshot, now: Date) {
        let logged = today.pace.loggedBottles
        let isToday = today.pace.status != .goalMet
            && LiveActivityController.waitsForWake(today.window.wake, logged: logged, now: now)
        let window = isToday ? today.window : today.tomorrowWindow
        let target = isToday ? today.target : today.tomorrowTarget
        self.init(
            loggedBottles: isToday ? logged : 0,
            targetBottles: target.bottles,
            bottleOz: target.bottleOz,
            wake: window.wake,
            cutoff: window.cutoffStart
        )
    }
}
