import FillCore
import Foundation
import SwiftData
import Testing
@testable import Fill

private typealias ActivityState = FillActivityAttributes.ContentState

private let noon = Date(timeIntervalSince1970: 1_781_524_800) // 2026-06-15 12:00 UTC

@MainActor final class FakeActivityClient: LiveActivityClient {
    struct Failure: Error {}

    var enabled = true
    var startFails = false
    var holdsNextUpdate = false
    var running: [RunningActivity] = []
    var starts = 0
    /// Every state handed over by start or update.
    private(set) var shown: [FillActivityAttributes.ContentState] = []
    private(set) var finals: [FillActivityAttributes.ContentState] = []
    private var held: CheckedContinuation<Void, Never>?
    var isHolding: Bool { held != nil }

    func release() {
        held?.resume()
        held = nil
    }

    func areEnabled() async -> Bool { enabled }
    func activities() async -> [RunningActivity] { running }

    func start(_ state: FillActivityAttributes.ContentState, startedAt: Date) async throws {
        if startFails { throw Failure() }
        starts += 1
        running.append(RunningActivity(id: "activity-\(starts)", startedAt: startedAt, isLive: true))
        shown.append(state)
    }

    func update(id: String, state: FillActivityAttributes.ContentState) async {
        if holdsNextUpdate {
            holdsNextUpdate = false
            await withCheckedContinuation { held = $0 }
        }
        shown.append(state)
    }

    func end(id: String, final: FillActivityAttributes.ContentState?) async {
        running.removeAll { $0.id == id }
        if let final { finals.append(final) }
    }
}

private func state(logged: Double = 1, lastLog: FillActivityAttributes.LastLog? = nil) -> ActivityState {
    ActivityState(
        loggedBottles: logged,
        targetBottles: 4.5,
        bottleOz: 24,
        wake: noon.addingTimeInterval(-4 * 3600),
        cutoff: noon.addingTimeInterval(10 * 3600),
        lastLog: lastLog
    )
}

private func running(_ id: String, hoursAgo: Double) -> RunningActivity {
    RunningActivity(id: id, startedAt: noon.addingTimeInterval(-hoursAgo * 3600), isLive: true)
}

@MainActor private final class Sleeps {
    var durations: [Duration] = []
}

@MainActor private final class ZoneBox {
    var calendar: Calendar

    init(calendar: Calendar) {
        self.calendar = calendar
    }
}

@MainActor private final class StoreClock {
    var now = noon
}

@MainActor struct LiveActivityControllerTests {
    private let client = FakeActivityClient()

    private func apply(_ state: ActivityState?, mayRestart: Bool = false, now: Date = noon) async {
        let controller = LiveActivityController(client: client)
        await controller.submit(state, mayRestart: mayRestart, now: now).value
    }

    @Test func aLogRestartsOnlyAnActivityOverFourHoursOld() async {
        client.running = [running("old", hoursAgo: 5)]
        await apply(state())
        #expect(client.running.map(\.id) == ["old"])
        await apply(state(), mayRestart: true)
        #expect(client.running.map(\.id) == ["activity-1"])
        await apply(state(), mayRestart: true, now: noon.addingTimeInterval(4 * 3600))
        #expect(client.starts == 1)
    }

    @Test func adoptsTheNewestAndEndsDuplicates() async {
        client.running = [running("older", hoursAgo: 2), running("newer", hoursAgo: 1)]
        await apply(state())
        #expect(client.running.map(\.id) == ["newer"])
        #expect(client.starts == 0)
    }

    @Test func endsAtTheCutoffBeforeWakeAndBeforeSetup() async {
        let early = noon.addingTimeInterval(-5 * 3600)
        let cases: [(ActivityState?, Date)] = [
            (state(), noon.addingTimeInterval(10 * 3600)),
            (state(logged: 0), early),
            (nil, noon)
        ]
        for (next, now) in cases {
            client.running = [running("one", hoursAgo: 1)]
            await apply(next, now: now)
            #expect(client.running.isEmpty)
        }
        #expect(client.starts == 0)
        #expect(client.finals.isEmpty)
        await apply(state(logged: 1), now: early)
        #expect(client.starts == 1)
    }

    @Test func aGoalEndsWithAFinalState() async {
        client.running = [running("one", hoursAgo: 1)]
        await apply(state(logged: 4.5))
        #expect(client.running.isEmpty)
        #expect(client.finals.map(\.loggedBottles) == [4.5])
    }

    @Test func theNewestUpdateWins() async {
        client.running = [running("one", hoursAgo: 1)]
        client.holdsNextUpdate = true
        let controller = LiveActivityController(client: client)
        let first = controller.submit(state(logged: 1), mayRestart: false, now: noon)
        while !client.isHolding { await Task.yield() }
        controller.submit(state(logged: 2), mayRestart: false, now: noon)
        controller.submit(state(logged: 3), mayRestart: false, now: noon)
        client.release()
        await first.value
        #expect(client.shown.map(\.loggedBottles) == [1, 3])
    }

    @Test func undoIsRemovedWhenItsWindowEnds() async {
        let sleeps = Sleeps()
        let controller = LiveActivityController(client: client, sleep: { duration in
            await MainActor.run { sleeps.durations.append(duration) }
        })
        let last = FillActivityAttributes.LastLog(id: "id", label: "+1", undoUntil: noon.addingTimeInterval(6))
        await controller.submit(state(lastLog: last), mayRestart: false, now: noon).value
        await controller.expiry?.value
        await controller.worker?.value
        #expect(sleeps.durations == [.seconds(6)])
        #expect(client.shown.last?.lastLog == nil)
        #expect(client.starts == 1)
    }
}

@MainActor struct LiveActivityModelTests {
    private let center = FakeCenter()
    private let client = FakeActivityClient()

    private func makeModel(onboarded: Bool = true, minutesAgo: [Int] = []) -> AppModel {
        var options = LaunchOptions()
        options.now = noon
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = onboarded
        options.logMinutesAgo = minutesAgo
        return AppModel(options: options, center: center, reloadWidgets: {}, activities: client)
    }

    @Test func startsOnForegroundAndStaysSingle() async throws {
        let model = makeModel()
        await model.refresh()
        model.stopRefreshing()
        #expect(client.starts == 1)
        try await model.logFromIntent(.half, source: .app)
        try await model.logFromIntent(.half, source: .app)
        #expect(client.running.count == 1)
        #expect(client.starts == 1)
        #expect(client.shown.last?.loggedBottles == 1)
    }

    @Test func endsAtTheGoal() async throws {
        let model = makeModel()
        for _ in 0..<5 {
            try await model.logFromIntent(.full, source: .app)
        }
        #expect(client.running.isEmpty)
        #expect(client.finals.count == 1)
    }

    @Test func endsBeforeSetup() async {
        client.running = [running("left-over", hoursAgo: 1)]
        let model = makeModel(onboarded: false)
        await model.refresh()
        model.stopRefreshing()
        #expect(client.running.isEmpty)
        #expect(client.starts == 0)
    }

    @Test func aDisabledOrFailingActivityStillLogs() async throws {
        client.enabled = false
        let model = makeModel()
        try await model.logFromIntent(.full, source: .app)
        client.enabled = true
        client.startFails = true
        try await model.logFromIntent(.full, source: .app)
        #expect(model.today?.drinks.count == 2)
        #expect(client.running.isEmpty)
        #expect(model.errorMessage == nil)
    }

    @Test func theLastLogCanBeUndone() async throws {
        let model = makeModel()
        try await model.logFromIntent(.full, source: .liveActivity)
        let drink = try #require(model.today?.drinks.first)
        let last = try #require(client.shown.last?.lastLog)
        #expect(last.id == drink.id.uuidString)
        #expect(last.label == "+1")
        #expect(last.undoUntil == drink.timestamp.addingTimeInterval(6))
        try await model.undoFromIntent(logID: drink.id)
        #expect(model.today?.drinks.isEmpty == true)
        #expect(client.shown.last?.lastLog == nil)
    }

    @Test func aLateUndoDeletesNothing() async throws {
        let model = makeModel(minutesAgo: [1])
        model.start()
        let id = try #require(model.today?.drinks.first?.id)
        try await model.undoFromIntent(logID: id)
        #expect(model.today?.drinks.count == 1)
    }
}

@MainActor struct RecentDrinksTests {
    private static let day: TimeInterval = 86_400

    @Test func coversTheLastDayKeysOldestFirst() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let clock = StoreClock()
        let store = HydrationStore(
            container: try StoreContainer.make(inMemory: true),
            calendar: { calendar },
            now: { clock.now }
        )
        #expect(try store.recentDrinks(days: 7).isEmpty)
        for daysAgo in [7.0, 6, 0] {
            clock.now = noon.addingTimeInterval(-daysAgo * Self.day)
            _ = try store.log(.full, source: .app)
        }
        clock.now = noon
        let sixDaysAgo = noon.addingTimeInterval(-6 * Self.day)
        #expect(try store.recentDrinks(days: 7).map(\.timestamp) == [sixDaysAgo, noon])
        #expect(try store.recentDrinks(days: 1).map(\.timestamp) == [noon])
        #expect(try store.recentStart(days: 7) == sixDaysAgo.addingTimeInterval(-12 * 3600))
    }

    /// In New York the drink's stored key is a day older than the one its time has in Tokyo.
    @Test func aTimeZoneChangeKeepsEveryDrinkAfterTheStart() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let zone = ZoneBox(calendar: calendar)
        let clock = StoreClock()
        let store = HydrationStore(
            container: try StoreContainer.make(inMemory: true),
            calendar: { zone.calendar },
            now: { clock.now }
        )
        // June 8, 23:00 in New York; June 9, 12:00 in Tokyo.
        clock.now = noon.addingTimeInterval(-6 * Self.day - 9 * 3600)
        _ = try store.log(.full, source: .app)
        clock.now = noon
        zone.calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        #expect(try store.recentStart(days: 7) <= noon.addingTimeInterval(-6 * Self.day - 9 * 3600))
        #expect(try store.recentDrinks(days: 7).count == 1)
    }
}
