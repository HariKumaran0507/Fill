import FillCore
import Foundation
import Testing
@testable import Fill

@MainActor final class FakeAlarms: AlarmClient {
    static let failure = NSError(domain: "Fake", code: 7)

    var isSupported = true
    var permission = AlarmPermission.notAsked
    var grants = true
    var permissionError: (any Error)?
    var scheduleError: (any Error)?
    var failsOnce = false
    var holdsNextSchedule = false
    var permissionRequests = 0
    var scheduled: [AlarmRequest] = []
    var stops = 0
    private var held: CheckedContinuation<Void, Never>?
    var isHolding: Bool { held != nil }

    func release() {
        held?.resume()
        held = nil
    }

    func requestPermission() async throws -> Bool {
        permissionRequests += 1
        if let permissionError { throw permissionError }
        permission = grants ? .allowed : .denied
        return grants
    }

    func removeScheduled() { scheduled = [] }
    func stopRinging() { stops += 1 }

    func schedule(_ request: AlarmRequest) async throws {
        if holdsNextSchedule {
            holdsNextSchedule = false
            await withCheckedContinuation { held = $0 }
        }
        if let scheduleError { throw scheduleError }
        if failsOnce {
            failsOnce = false
            throw Self.failure
        }
        scheduled.append(request)
    }
}

@MainActor struct AlarmTests {
    private let client = FakeAlarms()
    private let center = FakeCenter()
    private let defaults = UserDefaults(suiteName: "AlarmTests-\(UUID().uuidString)") ?? .standard
    private let start = Date(timeIntervalSince1970: 1_781_524_800)

    private var request: AlarmRequest {
        AlarmRequest(fireDate: start, title: "Drink", drankTitle: "Drank +24 oz")
    }

    private func enabledAlarms() async -> AlarmScheduler {
        let alarms = AlarmScheduler(client: client, defaults: defaults)
        await alarms.setEnabled(true)
        return alarms
    }

    private func date(_ minutes: Int) -> Date {
        start.addingTimeInterval(Double(minutes) * 60)
    }

    private func identifier(_ minutes: Int, _ ordinal: PlannedNudge.Ordinal) -> String {
        "nudge-\(Int(date(minutes).timeIntervalSince1970))-\(ordinal.rawValue)"
    }

    private func schedule(_ items: [(Int, PlannedNudge.Ordinal)]) -> NudgeSchedule {
        let requests = items.map { minutes, ordinal in
            let nudge = PlannedNudge(fireDate: date(minutes), ordinal: ordinal, isAnchor: false)
            return NudgeRequest(nudge: nudge, title: "Drink", body: "Water")
        }
        return NudgeSchedule(requests: requests, bottleOz: 24, intensity: .standard, allowsTimeSensitive: false)
    }

    @Test func offByDefaultAndAsksNothing() async {
        let alarms = AlarmScheduler(client: client, defaults: defaults)
        #expect(!alarms.isEnabled)
        #expect(alarms.state == .off)
        #expect(await alarms.schedule(request) == false)
        #expect(client.permissionRequests == 0)
        #expect(client.scheduled.isEmpty)
    }

    @Test func choicePersists() async {
        _ = await enabledAlarms()
        let reopened = AlarmScheduler(client: client, defaults: defaults)
        #expect(reopened.isEnabled)
        #expect(reopened.state == .active)
        #expect(client.permissionRequests == 1)
    }

    @Test func refusalKeepsTheChoice() async {
        client.grants = false
        let alarms = await enabledAlarms()
        #expect(alarms.isEnabled)
        #expect(alarms.state == .denied)
        #expect(AlarmScheduler(client: client, defaults: defaults).state == .denied)
        #expect(await alarms.schedule(request) == false)
        #expect(client.scheduled.isEmpty)
    }

    @Test func failedPermissionRequestStaysOff() async {
        client.permissionError = FakeAlarms.failure
        let alarms = await enabledAlarms()
        #expect(!alarms.isEnabled)
        #expect(!alarms.isRequesting)
        #expect(alarms.state == .failed("Fake 7"))
        #expect(!AlarmScheduler(client: client, defaults: defaults).isEnabled)
    }

    @Test func turningOffClearsAndStops() async {
        let alarms = AlarmScheduler(client: client, defaults: defaults)
        var changes = 0
        alarms.onChange = { changes += 1 }
        await alarms.setEnabled(true)
        #expect(await alarms.schedule(request))
        await alarms.setEnabled(false)
        #expect(changes == 2)
        #expect(alarms.state == .off)
        #expect(client.scheduled.isEmpty)
        #expect(client.stops == 1)
        #expect(!AlarmScheduler(client: client, defaults: defaults).isEnabled)
    }

    @Test func unsupportedNeverAlarms() async throws {
        client.isSupported = false
        client.permission = .allowed
        defaults.set(true, forKey: "missedNudgeAlarm")
        let alarms = await enabledAlarms()
        #expect(!alarms.isSupported)
        #expect(!alarms.isEnabled)
        let scheduler = NotificationScheduler(center: center, alarms: alarms)
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        #expect(center.pending.map(\.identifier) == [identifier(10, .followUp)])
        #expect(client.permissionRequests == 0)
        #expect(client.scheduled.isEmpty)
    }

    @Test func onlyFollowUpsBecomeAlarms() async throws {
        let scheduler = NotificationScheduler(center: center, alarms: await enabledAlarms())
        try await scheduler.reschedule(schedule([(10, .first), (40, .followUp), (90, .first), (120, .followUp)]))
        #expect(center.pending.map(\.identifier) == [identifier(10, .first), identifier(90, .first)])
        #expect(client.scheduled.map(\.fireDate) == [date(40), date(120)])
        #expect(client.scheduled.map(\.title) == ["Drink", "Drink"])
        #expect(client.scheduled.map(\.drankTitle) == ["Drank +24 oz", "Drank +24 oz"])
    }

    @Test func failedAlarmFallsBackToNotification() async throws {
        let alarms = await enabledAlarms()
        client.scheduleError = FakeAlarms.failure
        let scheduler = NotificationScheduler(center: center, alarms: alarms)
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        #expect(center.pending.map(\.identifier) == [identifier(10, .followUp)])
        #expect(alarms.state == .failed("Fake 7"))
        client.scheduleError = nil
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        #expect(center.pending.isEmpty)
        #expect(alarms.state == .active)
    }

    @Test func aLaterSuccessKeepsTheReasonShown() async throws {
        let alarms = await enabledAlarms()
        client.failsOnce = true
        let scheduler = NotificationScheduler(center: center, alarms: alarms)
        try await scheduler.reschedule(schedule([(10, .followUp), (60, .followUp)]))
        #expect(center.pending.map(\.identifier) == [identifier(10, .followUp)])
        #expect(client.scheduled.map(\.fireDate) == [date(60)])
        #expect(alarms.state == .failed("Fake 7"))
    }

    @Test func revokedPermissionFallsBackToNotification() async throws {
        let alarms = await enabledAlarms()
        client.permission = .denied
        let scheduler = NotificationScheduler(center: center, alarms: alarms)
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        #expect(center.pending.map(\.identifier) == [identifier(10, .followUp)])
        #expect(alarms.state == .denied)
        #expect(client.scheduled.isEmpty)
    }

    @Test func reschedulingReplacesOldAlarms() async throws {
        let scheduler = NotificationScheduler(center: center, alarms: await enabledAlarms())
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        try await scheduler.reschedule(schedule([(20, .followUp)]))
        #expect(client.scheduled.map(\.fireDate) == [date(20)])
    }

    @Test func deniedNotificationsMeanNoAlarms() async throws {
        let scheduler = NotificationScheduler(center: center, alarms: await enabledAlarms())
        try await scheduler.reschedule(schedule([(10, .followUp)]))
        center.status = .denied
        try await scheduler.reschedule(schedule([(20, .followUp)]))
        #expect(client.scheduled.isEmpty)
        #expect(center.pending.isEmpty)
    }

    @Test func turningOffDuringScheduleLeavesNoAlarm() async {
        let alarms = await enabledAlarms()
        client.holdsNextSchedule = true
        let pending = Task { await alarms.schedule(request) }
        while !client.isHolding { await Task.yield() }
        await alarms.setEnabled(false)
        client.release()
        #expect(await pending.value == false)
        #expect(client.scheduled.isEmpty)
        #expect(alarms.state == .off)
    }
}

@MainActor struct AlarmModelTests {
    private let client = FakeAlarms()
    private let center = FakeCenter()

    private func makeModel() async -> AppModel {
        var options = LaunchOptions()
        options.now = Date(timeIntervalSince1970: 1_781_524_800) // 2026-06-15 12:00 UTC
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = true
        let defaults = UserDefaults(suiteName: "AlarmModelTests-\(UUID().uuidString)") ?? .standard
        let alarms = AlarmScheduler(client: client, defaults: defaults)
        let activities = FakeActivityClient()
        let model = AppModel(options: options, center: center, activities: activities, alarms: alarms)
        model.start()
        await alarms.setEnabled(true)
        await model.refresh()
        model.stopRefreshing()
        return model
    }

    @Test func theSwitchMovesSecondNudgesToAlarmsAndBack() async {
        let model = await makeModel()
        #expect(!client.scheduled.isEmpty)
        #expect(center.pending.allSatisfy { $0.identifier.hasSuffix("-1") })
        await model.alarms.setEnabled(false)
        await model.refresh()
        model.stopRefreshing()
        #expect(client.scheduled.isEmpty)
        #expect(center.pending.contains { $0.identifier.hasSuffix("-2") })
    }

    /// The second tap is debounced, yet still answers the alarm.
    @Test func drankOnTheAlarmLogsAndStopsIt() async throws {
        let model = await makeModel()
        try await model.logFromIntent(.full, source: .alarm)
        #expect(model.today?.drinks.map(\.source) == [.alarm])
        let stops = client.stops
        #expect(stops > 0)
        try await model.logFromIntent(.full, source: .alarm)
        #expect(model.today?.drinks.count == 1)
        #expect(client.stops == stops + 1)
    }

    @Test func aMuteStopsItAndOpeningFillDoesNot() async {
        let model = await makeModel()
        #expect(client.stops == 0)
        model.muteTwoHours()
        #expect(client.stops == 1)
    }

    @Test func aLowerTargetThatMeetsTheGoalStopsIt() async throws {
        let model = await makeModel()
        for _ in 0..<2 {
            try await model.logFromIntent(.full, source: .app)
        }
        let stops = client.stops
        var draft = model.profile
        draft.manualTargetOverrideOz = 48
        #expect(model.save(draft))
        #expect(client.stops == stops + 1)
    }

    @Test func theGoalLeavesNoAlarmToday() async throws {
        let model = await makeModel()
        for _ in 0..<5 {
            try await model.logFromIntent(.full, source: .app)
        }
        let end = try #require(model.today?.window.end)
        #expect(client.scheduled.allSatisfy { $0.fireDate > end })
    }
}
