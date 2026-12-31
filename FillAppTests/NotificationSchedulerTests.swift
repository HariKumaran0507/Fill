import FillCore
import Foundation
import Testing
import UserNotifications
@testable import Fill

@MainActor final class FakeCenter: NotificationCenterClient {
    struct Failure: Error {}

    var status: UNAuthorizationStatus = .authorized
    var categories: Set<UNNotificationCategory> = []
    var pending: [UNNotificationRequest] = []
    var deliveredClears = 0
    var failingIDs: Set<String> = []
    var holdsNextAdd = false
    private var held: CheckedContinuation<Void, Never>?
    var isHolding: Bool { held != nil }

    func release() {
        held?.resume()
        held = nil
    }

    func setCategories(_ categories: Set<UNNotificationCategory>) { self.categories = categories }
    func removeAllPending() { pending = [] }
    func removeAllDelivered() { deliveredClears += 1 }
    func authorizationStatus() async -> UNAuthorizationStatus { status }
    func requestAuthorization() async throws -> Bool { status == .authorized }

    func add(_ request: UNNotificationRequest) async throws {
        if holdsNextAdd {
            holdsNextAdd = false
            await withCheckedContinuation { held = $0 }
        }
        if failingIDs.contains(request.identifier) { throw Failure() }
        pending.append(request)
    }
}

@MainActor struct NotificationSchedulerTests {
    private let start = Date(timeIntervalSince1970: 1_781_524_800)

    private func schedule(_ minutes: [Int], bottleOz: Double = 24, urgent: Bool = false) -> NudgeSchedule {
        let requests = minutes.map { offset in
            let fireDate = start.addingTimeInterval(Double(offset) * 60)
            let nudge = PlannedNudge(fireDate: fireDate, ordinal: .first, isAnchor: false)
            return NudgeRequest(nudge: nudge, title: "Drink", body: "Water")
        }
        return NudgeSchedule(
            requests: requests,
            bottleOz: bottleOz,
            intensity: .standard,
            allowsTimeSensitive: urgent
        )
    }

    private func identifier(_ minutes: Int) -> String {
        "nudge-\(1_781_524_800 + minutes * 60)-1"
    }

    @Test func schedulesAbsoluteUTCTimes() async throws {
        let center = FakeCenter()
        try await NotificationScheduler(center: center).reschedule(schedule([10, 40]))
        #expect(center.pending.map(\.identifier) == [identifier(10), identifier(40)])
        let trigger = try #require(center.pending.first?.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.timeZone?.secondsFromGMT() == 0)
        #expect(!trigger.repeats)
        let date = Calendar(identifier: .gregorian).date(from: trigger.dateComponents)
        #expect(date == start.addingTimeInterval(600))
    }

    @Test(arguments: [(24.0, "Drank +24 oz"), (32.0, "Drank +32 oz"), (12.5, "Drank +12.5 oz")])
    func categoryFollowsBottle(bottleOz: Double, title: String) async throws {
        let center = FakeCenter()
        try await NotificationScheduler(center: center).reschedule(schedule([10], bottleOz: bottleOz))
        let category = try #require(center.categories.first)
        #expect(category.identifier == "NUDGE")
        #expect(category.actions.map(\.identifier) == ["LOG_FULL", "MUTE_2H"])
        #expect(category.actions.map(\.title) == [title, "Mute 2 hrs"])
        #expect(category.actions.allSatisfy { $0.options.isEmpty })
        #expect(center.pending.first?.content.categoryIdentifier == "NUDGE")
    }

    @Test(arguments: [(24.0, "Drank +710 mL"), (32.0, "Drank +946 mL")])
    func actionTitleFollowsMetricSetting(bottleOz: Double, title: String) async throws {
        let center = FakeCenter()
        var metric = schedule([10], bottleOz: bottleOz)
        metric.usesMetric = true
        try await NotificationScheduler(center: center).reschedule(metric)
        let category = try #require(center.categories.first)
        #expect(category.actions.first?.title == title)
    }

    @Test func interruptionLevelFollowsSetting() async throws {
        let center = FakeCenter()
        let scheduler = NotificationScheduler(center: center)
        try await scheduler.reschedule(schedule([10]))
        #expect(center.pending.first?.content.interruptionLevel == .active)
        try await scheduler.reschedule(schedule([10], urgent: true))
        #expect(center.pending.first?.content.interruptionLevel != .active)
    }

    @Test func nudgesUseTheBundledChime() async throws {
        let center = FakeCenter()
        try await NotificationScheduler(center: center).reschedule(schedule([10]))
        let chime = UNNotificationSound(named: UNNotificationSoundName("nudge-soft.caf"))
        #expect(center.pending.first?.content.sound == chime)
    }

    @Test(arguments: [UNAuthorizationStatus.denied, .notDetermined])
    func unauthorizedSchedulesNothing(status: UNAuthorizationStatus) async throws {
        let center = FakeCenter()
        let scheduler = NotificationScheduler(center: center)
        try await scheduler.reschedule(schedule([10]))
        center.status = status
        try await scheduler.reschedule(schedule([20]))
        #expect(center.pending.isEmpty)
    }

    @Test func onlyNewestScheduleSurvivesOverlap() async {
        let center = FakeCenter()
        let scheduler = NotificationScheduler(center: center)
        center.holdsNextAdd = true
        let first = scheduler.submit(schedule([10, 20]))
        while !center.isHolding { await Task.yield() }
        let second = scheduler.submit(schedule([30, 40]))
        let third = scheduler.submit(schedule([50, 60]))
        center.release()
        for task in [first, second, third] { _ = await task.value }
        #expect(center.pending.map(\.identifier) == [identifier(50), identifier(60)])
    }

    @Test func failedAddKeepsTheOthersAndThrows() async {
        let center = FakeCenter()
        center.failingIDs = [identifier(10)]
        let scheduler = NotificationScheduler(center: center)
        await #expect(throws: FakeCenter.Failure.self) {
            try await scheduler.reschedule(schedule([10, 20]))
        }
        #expect(center.pending.map(\.identifier) == [identifier(20)])
    }
}
