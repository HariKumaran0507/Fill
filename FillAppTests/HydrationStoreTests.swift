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
private func june(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    let parts = DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute)
    return utc.date(from: parts) ?? .distantPast
}

@MainActor
private final class FakeClock {
    var now = june(1, 7, 30)
    var changes = 0
}

@MainActor
private struct Harness {
    let clock = FakeClock()
    let container: ModelContainer
    let store: HydrationStore

    init() throws {
        let clock = self.clock
        container = try StoreContainer.make(inMemory: true)
        store = HydrationStore(container: container, calendar: { utc }, now: { clock.now })
        store.afterChange = { clock.changes += 1 }
    }

    func days() throws -> [DayContext] {
        let reader = ModelContext(container)
        return try reader.fetch(FetchDescriptor<DayContext>(sortBy: [SortDescriptor(\.dayKey)]))
    }

    func storedNudges() throws -> [PlannedNudge] {
        let data = try #require(days().last).plannedNudges
        return data.isEmpty ? [] : try JSONDecoder().decode([PlannedNudge].self, from: data)
    }

    func save(_ edit: (inout ProfileDraft) -> Void) throws {
        var draft = try store.profile()
        edit(&draft)
        try store.save(draft)
    }
}

private func time(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, calendar: utc, timeZone: utc.timeZone))
}

@MainActor
struct HydrationStoreTests {
    @Test func savingCompletesOnboardingAndRoundTrips() throws {
        let harness = try Harness()
        #expect(try !harness.store.hasCompletedOnboarding)
        #expect(try harness.store.profile() == ProfileDraft())
        var draft = ProfileDraft()
        draft.weightLbs = 200
        draft.intensity = .gentle
        draft.manualTargetOverrideOz = 100
        draft.usesMetric = true
        try harness.store.save(draft)
        #expect(try harness.store.hasCompletedOnboarding)
        #expect(try harness.store.profile() == draft)
        #expect(harness.clock.changes == 1)
    }

    @Test func validationLimits() {
        func fields(_ edit: (inout ProfileDraft) -> Void) -> [String] {
            var draft = ProfileDraft()
            edit(&draft)
            return HydrationStore.validate(draft).compactMap { error -> String? in
                if case .invalid(let field, _) = error { return field }
                return nil
            }
        }
        #expect(fields { _ in }.isEmpty)
        #expect(fields { $0.weightLbs = 79 } == ["weight"])
        #expect(fields { $0.weightLbs = .nan } == ["weight"])
        #expect(fields { $0.age = 101 } == ["age"])
        #expect(fields { $0.bottleOz = 7 } == ["bottle"])
        #expect(fields { $0.bottleOz = .infinity } == ["bottle"])
        #expect(fields { $0.sleepMinutes = 450 } == ["sleep"])
        #expect(fields { $0.sleepMinutes = 569 } == ["sleep"])
        #expect(fields { $0.sleepMinutes = 570 }.isEmpty)
        #expect(fields { $0.wakeMinutes = 1380; $0.sleepMinutes = 60 }.isEmpty)
        #expect(fields { $0.cutoffBufferMinutes = 40 } == ["cutoff"])
        #expect(fields { $0.cutoffBufferMinutes = 195 } == ["cutoff"])
        #expect(fields { $0.manualTargetOverrideOz = 47 } == ["target"])
        #expect(fields { $0.manualTargetOverrideOz = 201 } == ["target"])
        #expect(fields { $0.manualTargetOverrideOz = .nan } == ["target"])
        #expect(fields { $0.manualTargetOverrideOz = 48 }.isEmpty)
    }

    @Test func invalidInputChangesNothing() throws {
        let harness = try Harness()
        var draft = ProfileDraft()
        draft.age = 5
        #expect(throws: StoreError.self) { try harness.store.save(draft) }
        #expect(throws: StoreError.self) { _ = try harness.store.log(.ounces(129), source: .app) }
        #expect(throws: StoreError.self) { _ = try harness.store.log(.ounces(.nan), source: .app) }
        #expect(try !harness.store.hasCompletedOnboarding)
        #expect(try harness.store.today().drinks.isEmpty)
        #expect(harness.clock.changes == 0)
    }

    @Test func failedSaveRollsBackWithoutNotifying() throws {
        let harness = try Harness()
        _ = try harness.store.today()
        harness.store.persist = { _ in throw CocoaError(.fileWriteUnknown) }
        #expect(throws: StoreError.saveFailed) { _ = try harness.store.log(.full, source: .app) }
        #expect(throws: StoreError.saveFailed) { try harness.store.save(ProfileDraft()) }
        #expect(harness.clock.changes == 0)
        #expect(try harness.store.today().drinks.isEmpty)
        #expect(try !harness.store.hasCompletedOnboarding)
    }

    @Test func logsUndoAndNotifyOncePerWrite() throws {
        let harness = try Harness()
        _ = try harness.store.today()
        #expect(harness.clock.changes == 0)
        try harness.store.undoLast()
        #expect(harness.clock.changes == 0)
        _ = try harness.store.log(.full, source: .app)
        harness.clock.now = june(1, 8)
        let outcome = try harness.store.log(.half, source: .app)
        _ = try harness.store.log(.ounces(6), source: .app)
        #expect(harness.clock.changes == 3)
        #expect(try harness.store.today().pace.loggedOz == 42)
        guard case .logged(let halfID) = outcome else {
            Issue.record("expected a new log")
            return
        }
        #expect(try harness.store.undo(logID: halfID))
        #expect(try !harness.store.undo(logID: halfID))
        #expect(harness.clock.changes == 4)
        try harness.store.undoLast()
        #expect(harness.clock.changes == 5)
        #expect(try harness.store.today().drinks.count == 1)
    }

    @Test func debouncesOnlyOutsideTheApp() throws {
        let harness = try Harness()
        let start = harness.clock.now
        let first = try harness.store.log(.full, source: .widget)
        guard case .logged(let firstID) = first else {
            Issue.record("expected a new log")
            return
        }
        harness.clock.now = start.addingTimeInterval(1.4)
        #expect(try harness.store.log(.full, source: .widget) == .debounced(firstID))
        #expect(harness.clock.changes == 1)
        harness.clock.now = start.addingTimeInterval(1.6)
        _ = try harness.store.log(.full, source: .nfc)
        _ = try harness.store.log(.full, source: .app)
        #expect(try harness.store.today().drinks.count == 3)
    }

    @Test func slotTapsAddAndRemove() throws {
        let harness = try Harness()
        try harness.store.tapSlot(3)
        #expect(try harness.store.today().pace.loggedBottles == 3)
        try harness.store.tapSlot(3)
        #expect(try harness.store.today().pace.loggedBottles == 2)
        try harness.store.tapSlot(99)
        #expect(harness.clock.changes == 2)
    }

    @Test func bottleChangeKeepsOunces() throws {
        let harness = try Harness()
        _ = try harness.store.log(.full, source: .app)
        _ = try harness.store.log(.full, source: .app)
        try harness.save { $0.bottleOz = 32 }
        let today = try harness.store.today()
        #expect(today.pace.loggedOz == 48)
        #expect(today.pace.loggedBottles == 1.5)
        #expect(today.target.bottles == 3.5)
        #expect(try harness.days().first?.bottleOzSnapshot == 32)
        #expect(try harness.days().first?.targetOzSnapshot == 112)
    }

    @Test func pastDaySnapshotsAreFrozen() throws {
        let harness = try Harness()
        _ = try harness.store.today()
        harness.clock.now = june(2, 9)
        try harness.save { $0.weightLbs = 300 }
        let days = try harness.days()
        #expect(days.map(\.dayKey) == ["2026-06-01", "2026-06-02"])
        #expect(days.first?.targetOzSnapshot == 108)
        #expect(days.last?.targetOzSnapshot != 108)
    }

    @Test func lateNightLogCountsForTheSameDay() throws {
        let harness = try Harness()
        try harness.save { $0.wakeMinutes = 540; $0.sleepMinutes = 60 }
        harness.clock.now = june(1, 23)
        _ = try harness.store.log(.full, source: .app)
        harness.clock.now = june(2, 0, 30)
        _ = try harness.store.log(.full, source: .app)
        let today = try harness.store.today()
        #expect(today.window.dayKey.rawValue == "2026-06-01")
        #expect(today.drinks.count == 2)
        #expect(today.drinks.first?.timestamp == june(2, 0, 30))
    }
}

extension HydrationStoreTests {
    @Test func alcoholCarriesOverAndCanBeRemoved() throws {
        let harness = try Harness()
        try harness.store.setModifier(.drinkingToday, on: true)
        #expect(try !harness.store.today().showsAlcoholCarryOver)
        harness.clock.now = june(2, 8)
        let today = try harness.store.today()
        #expect(today.modifiers.alcoholLastNight)
        #expect(today.showsAlcoholCarryOver)
        #expect(today.showsElectrolyteTip)
        #expect(harness.clock.changes == 1)
        try harness.store.setModifier(.alcoholLastNight, on: false)
        #expect(try !harness.store.today().showsAlcoholCarryOver)
    }

    @Test func electrolyteTip() throws {
        let harness = try Harness()
        try harness.store.setModifier(.workout, on: true)
        #expect(try !harness.store.today().showsElectrolyteTip)
        try harness.store.setModifier(.heat, on: true)
        #expect(try harness.store.today().showsElectrolyteTip)
        try harness.store.setModifier(.electrolytes, on: true)
        #expect(try !harness.store.today().showsElectrolyteTip)
    }

    @Test func checkInCollapses() throws {
        let harness = try Harness()
        harness.clock.now = june(1, 11, 59)
        #expect(try !harness.store.today().isCheckInCollapsed)
        harness.clock.now = june(1, 12)
        #expect(try harness.store.today().isCheckInCollapsed)
        harness.clock.now = june(2, 8)
        try harness.store.dismissCheckIn()
        #expect(try harness.store.today().isCheckInCollapsed)
        harness.clock.now = june(3, 8)
        _ = try harness.store.log(.full, source: .app)
        #expect(try harness.store.today().isCheckInCollapsed)
    }

    @Test func nightShiftCollapsesFourHoursAfterWaking() throws {
        let harness = try Harness()
        try harness.save { $0.wakeMinutes = 1320; $0.sleepMinutes = 840 }
        harness.clock.now = june(2, 1, 59)
        #expect(try !harness.store.today().isCheckInCollapsed)
        harness.clock.now = june(2, 2)
        #expect(try harness.store.today().isCheckInCollapsed)
    }

    @Test func creatineLoadingCoversSevenDays() throws {
        let harness = try Harness()
        try harness.save { $0.isCreatineLoading = true }
        harness.clock.now = june(3, 9)
        try harness.save { $0.age = 30 }
        harness.clock.now = june(7, 9)
        #expect(try harness.store.profile().isCreatineLoading)
        #expect(try harness.store.today().target.bottles == 5.5)
        harness.clock.now = june(8, 9)
        #expect(try !harness.store.profile().isCreatineLoading)
        #expect(try harness.store.today().target.bottles == 4.5)
    }

    @Test func muteStopsAtCutoffAndSurvivesLogs() throws {
        let harness = try Harness()
        harness.clock.now = june(1, 21)
        #expect(try harness.store.muteTwoHours() == june(1, 22))
        _ = try harness.store.log(.full, source: .app)
        #expect(try harness.store.today().mutedUntil == june(1, 22))
        harness.clock.now = june(1, 22, 5)
        #expect(try harness.store.muteTwoHours() == nil)
        #expect(harness.clock.changes == 2)
    }

    @Test func nextNudgeNeedsNoReplan() throws {
        let harness = try Harness()
        #expect(try harness.store.today().nextNudge == june(1, 8))
        #expect(try harness.storedNudges().isEmpty)
        harness.clock.now = june(1, 23)
        #expect(try harness.store.today().nextNudge == nil)
    }

    @Test func nextNudgeMatchesWhatIsPending() throws {
        let harness = try Harness()
        _ = try harness.store.replan()
        harness.clock.now = june(1, 7, 50)
        #expect(try harness.store.today().nextNudge == june(1, 8))
        harness.clock.now = june(1, 14, 50)
        #expect(try harness.store.today().nextNudge == nil)
    }

    @Test func replanStoresThePlanAndKeepsDeliveredHistory() throws {
        let harness = try Harness()
        let first = try harness.store.replan()
        #expect(first.requests.count == 7)
        #expect(first.bottleOz == 24)
        #expect(first.intensity == .standard)
        #expect(!first.allowsTimeSensitive)
        #expect(try harness.storedNudges() == first.requests.map(\.nudge))
        #expect(harness.clock.changes == 0)
        harness.clock.now = june(1, 8, 5)
        let second = try harness.store.replan()
        #expect(second.requests.first?.nudge.fireDate == june(1, 8, 38))
        #expect(second.requests.first?.nudge.ordinal == .followUp)
        #expect(try harness.storedNudges().first?.fireDate == june(1, 8))
    }

    /// Planned the evening before: 8:00, 8:38, 11:36 and later.
    @Test(arguments: [(8, 20, 8, 40), (9, 0, 11, 36), (10, 30, 11, 36)])
    func openingFillInTheMorningCountsDeliveredNudges(hour: Int, minute: Int, nextHour: Int, next: Int) throws {
        let harness = try Harness()
        harness.clock.now = june(1, 21)
        _ = try harness.store.replan()
        harness.clock.now = june(2, hour, minute)
        for _ in 0..<2 {
            let nudge = try #require(harness.store.replan().requests.first?.nudge)
            #expect(nudge.fireDate == june(2, nextHour, next))
            #expect(nudge.ordinal == (nextHour == 8 ? .followUp : .first))
        }
    }

    @Test func undoDoesNotAllowExtraNudges() throws {
        let harness = try Harness()
        _ = try harness.store.replan()
        // 8:00 and 8:38 have fired.
        harness.clock.now = june(1, 8, 40)
        _ = try harness.store.log(.full, source: .app)
        _ = try harness.store.replan()
        harness.clock.now = june(1, 8, 42)
        try harness.store.undoLast()
        #expect(try harness.store.replan().requests.first?.nudge.fireDate == june(1, 11, 36))
    }

    @Test func writesDropPendingNudges() throws {
        let harness = try Harness()
        _ = try harness.store.replan()
        _ = try harness.store.log(.full, source: .app)
        #expect(try harness.storedNudges().isEmpty)
        _ = try harness.store.replan()
        try harness.store.undoLast()
        #expect(try harness.storedNudges().isEmpty)
        _ = try harness.store.replan()
        try harness.store.tapSlot(1)
        #expect(try harness.storedNudges().isEmpty)
        _ = try harness.store.replan()
        _ = try harness.store.muteTwoHours()
        #expect(try harness.storedNudges().isEmpty)
    }

    @Test func nudgeCopy() throws {
        let harness = try Harness()
        let requests = try harness.store.replan().requests
        let cutoff = time(june(1, 22))
        #expect(requests.first?.title == "Good morning")
        #expect(requests.first?.body == "Today's goal is 4.5 bottles. Start with a few sips.")
        #expect(requests.dropFirst().first?.title == "Still behind pace")
        #expect(requests.dropFirst().first?.body == "4.5 bottles left before \(cutoff).")
        #expect(requests.dropFirst(2).first?.title == "Time for a refill")
        #expect(requests.dropFirst(2).first?.body == "You're 1.3 bottles behind pace. Quick sip?")
    }

    @Test func nudgeCopyUsesSingularBottle() throws {
        let harness = try Harness()
        try harness.store.tapSlot(3)
        _ = try harness.store.log(.half, source: .app)
        let followUp = try harness.store.replan().requests.first { $0.nudge.ordinal == .followUp }
        #expect(followUp?.body == "1 bottle left before \(time(june(1, 22))).")
    }

    @Test func tomorrowUsesItsOwnTarget() throws {
        let harness = try Harness()
        try harness.store.setModifier(.workout, on: true)
        try harness.store.setModifier(.drinkingToday, on: true)
        let requests = try harness.store.replan().requests
        #expect(requests.first?.body == "Today's goal is 6 bottles. Start with a few sips.")
        #expect(requests.last?.nudge.fireDate == june(2, 8))
        #expect(requests.last?.body == "Today's goal is 5 bottles. Start with a few sips.")
    }
}
