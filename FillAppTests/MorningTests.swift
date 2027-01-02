import FillCore
import Foundation
import Testing
@testable import Fill

private let midnight = Date(timeIntervalSince1970: 1_781_481_600) // 2026-06-15 00:00 UTC
private let wake = midnight.addingTimeInterval(7.5 * 3600)
private let nextWake = wake.addingTimeInterval(86_400)

/// Default profile: wake 7:30, target 4.5 bottles.
@MainActor struct MorningTests {
    private let client = FakeActivityClient()

    private func makeModel(hour: Double) -> AppModel {
        var options = LaunchOptions()
        options.now = midnight.addingTimeInterval(hour * 3600)
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = true
        return AppModel(options: options, center: FakeCenter(), reloadWidgets: {}, activities: client)
    }

    @Test(arguments: [(6.0, wake), (12.0, nextWake), (23.0, nextWake)])
    func openingFillSchedulesTheNextWake(hour: Double, start: Date) async {
        let model = makeModel(hour: hour)
        await model.refresh()
        model.stopRefreshing()
        #expect(client.pending.map(\.startedAt) == [start])
        #expect(client.pending.first?.state?.loggedBottles == 0)
        #expect(client.pending.first?.state?.targetBottles == 4.5)
    }

    @Test func aDrinkBeforeWakeStartsTodayAndSchedulesTomorrow() async throws {
        let model = makeModel(hour: 6)
        try await model.logFromIntent(.full, source: .widget)
        #expect(client.running.count == 1)
        #expect(client.pending.map(\.startedAt) == [nextWake])
    }

    /// A bedtime drink must not use up the day's Live Activity.
    @Test func aDrinkLongBeforeWakeWaitsForWake() async throws {
        let model = makeModel(hour: 0.5)
        try await model.logFromIntent(.full, source: .widget)
        #expect(client.running.isEmpty)
        #expect(client.pending.map(\.startedAt) == [wake])
        #expect(client.pending.first?.state?.loggedBottles == 1)
    }

    /// iOS can refuse to schedule from a notification's button.
    @Test func aRefusedScheduleStillUpdatesTheWaitingOne() async throws {
        let model = makeModel(hour: 0.5)
        await model.refresh()
        model.stopRefreshing()
        client.scheduleFails = true
        try await model.logFromIntent(.full, source: .notification)
        #expect(client.pending.map(\.startedAt) == [wake])
        #expect(client.shown.last?.loggedBottles == 1)
    }

    @Test func tomorrowSurvivesTheGoalAndIncludesAlcohol() async throws {
        let model = makeModel(hour: 12)
        for _ in 0..<5 {
            try await model.logFromIntent(.full, source: .app)
        }
        #expect(client.running.isEmpty)
        #expect(client.pending.count == 1)
        model.setModifier(.drinkingToday, on: true)
        await model.refresh()
        model.stopRefreshing()
        #expect(client.pending.map { $0.state?.targetBottles } == [5])
    }

    @Test func laterNudgesFollowTheNextOne() throws {
        let model = makeModel(hour: 7.5)
        model.start()
        let today = try #require(model.today)
        let all = [try #require(today.nextNudge)] + today.laterNudges
        // The worked example in docs/design.md, 5.4.
        let minutes = all.map { Int($0.timeIntervalSince(midnight) / 60) }
        #expect(minutes == [480, 518, 696, 726, 858, 888])
    }
}
