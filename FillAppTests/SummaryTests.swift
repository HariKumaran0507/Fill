import FillCore
import Foundation
import SwiftData
import Testing
@testable import Fill

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}()

/// A time in June 2026 (UTC).
private func june(_ day: Int, _ hour: Int) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour)) ?? .distantPast
}

@MainActor
private final class SummaryClock {
    var now = june(1, 9)
}

@MainActor
private struct Fixture {
    let clock = SummaryClock()
    let container: ModelContainer
    let store: HydrationStore

    init() throws {
        let clock = self.clock
        container = try StoreContainer.make(inMemory: true)
        store = HydrationStore(container: container, calendar: { utc }, now: { clock.now })
    }

    func dayCount() throws -> Int {
        try ModelContext(container).fetchCount(FetchDescriptor<DayContext>())
    }

    func logFull(_ count: Int) throws {
        for _ in 0..<count {
            _ = try store.log(.full, source: .app)
        }
    }
}

@MainActor
struct SummaryTests {
    @Test func firstWeekShowsOnlyUsedDaysAndCountsGaps() throws {
        let fixture = try Fixture()
        try fixture.store.save(ProfileDraft())
        try fixture.logFull(2)
        fixture.clock.now = june(3, 9)
        try fixture.logFull(1)
        let week = try fixture.store.week()
        #expect(week.days.map(\.dayKey.rawValue) == ["2026-06-01", "2026-06-02", "2026-06-03"])
        #expect(week.days.map(\.bottles) == [2, 0, 1])
        #expect(week.days.map(\.isToday) == [false, false, true])
        #expect(week.averageBottles == 1)
        #expect(week.hitCount == 0)
    }

    @Test func oldDaysKeepTheirOwnTargetInTheCurrentBottle() throws {
        let fixture = try Fixture()
        var draft = ProfileDraft()
        draft.manualTargetOverrideOz = 48
        try fixture.store.save(draft)
        try fixture.logFull(2)
        fixture.clock.now = june(2, 9)
        draft.manualTargetOverrideOz = nil
        draft.bottleOz = 32
        try fixture.store.save(draft)
        _ = try fixture.store.log(.ounces(48), source: .app)
        let week = try fixture.store.week()
        #expect(week.days.map(\.bottles) == [1.5, 1.5])
        #expect(week.days.map(\.isHit) == [true, false])
        #expect(week.hitCount == 1)
    }

    @Test func weekIsSevenDaysAndNeverWrites() throws {
        let fixture = try Fixture()
        try fixture.store.save(ProfileDraft())
        fixture.clock.now = june(10, 9)
        let week = try fixture.store.week()
        #expect(week.days.count == 7)
        #expect(week.days.first?.dayKey.rawValue == "2026-06-04")
        #expect(try fixture.dayCount() == 1)
    }

    @Test func noWidgetEntriesBeforeSetup() throws {
        let fixture = try Fixture()
        #expect(try fixture.store.widgetEntries() == nil)
        #expect(try fixture.dayCount() == 0)
    }

    @Test func widgetEntriesDoNotCreateTheDay() throws {
        let fixture = try Fixture()
        try fixture.store.save(ProfileDraft())
        fixture.clock.now = june(2, 9)
        let entries = try #require(try fixture.store.widgetEntries())
        #expect(entries.first?.date == june(2, 9))
        #expect(entries.first?.status == .behindPace)
        #expect(try fixture.dayCount() == 1)
    }

    @Test func lastWidgetEntryIsTheNewDay() throws {
        let fixture = try Fixture()
        try fixture.store.save(ProfileDraft())
        try fixture.store.setModifier(.workout, on: true)
        try fixture.logFull(2)
        let entries = try #require(try fixture.store.widgetEntries())
        #expect(entries.first?.loggedBottles == 2)
        #expect(entries.first?.targetBottles == 5.5)
        #expect(entries.first?.fraction == 2 / 5.5)
        #expect(entries.last?.date == june(2, 0))
        #expect(entries.last?.loggedBottles == 0)
        #expect(entries.last?.fraction == 0)
        #expect(entries.last?.targetBottles == 4.5)
        #expect(entries.last?.bottleOz == 24)
    }

    @Test func sharedEntriesCoverTomorrowInOrder() throws {
        let fixture = try Fixture()
        try fixture.store.save(ProfileDraft())
        try fixture.logFull(2)
        let today = try #require(try fixture.store.widgetEntries())
        let both = try #require(try fixture.store.widgetEntries(throughTomorrow: true))
        #expect(Array(both.prefix(today.count)) == today)
        #expect(both.last?.date == june(3, 0))
        #expect(zip(both, both.dropFirst()).allSatisfy { $0.date < $1.date })
        let tomorrow = both.filter { $0.date >= june(2, 0) && $0.date < june(3, 0) }
        #expect(tomorrow.allSatisfy { $0.loggedBottles == 0 })
        #expect(tomorrow.contains { $0.status == .behindPace })
    }
}
