import FillCore
import Testing

@Suite struct WeekSummaryTests {
    private func record(_ key: String, _ logged: Double, target: Double = 96, bottle: Double = 24) -> DayRecord {
        DayRecord(dayKey: Fix.key(key), loggedOz: logged, targetOz: target, bottleOz: bottle)
    }

    private func summary(
        _ records: [DayRecord],
        today: String = "2026-06-10",
        firstUse: String?,
        bottle: Double = 24
    ) -> WeekSummary {
        WeekSummary(
            records: records,
            today: Fix.key(today),
            firstUse: firstUse.map { Fix.key($0) },
            currentBottleOz: bottle
        )
    }

    private func keys(_ today: String, _ count: Int) -> [String] {
        WeekSummary.dayKeys(endingAt: Fix.key(today), count: count).map(\.rawValue)
    }

    @Test func dayKeysCrossBoundaries() {
        #expect(keys("2026-03-02", 4) == ["2026-02-27", "2026-02-28", "2026-03-01", "2026-03-02"])
        #expect(keys("2027-01-02", 4) == ["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"])
        #expect(keys("2028-03-01", 3) == ["2028-02-28", "2028-02-29", "2028-03-01"])
    }

    @Test(arguments: ["", "nope", "2026-06", "2026-02-30", "2026-13-01"])
    func unparseableTodayStandsAlone(text: String) {
        #expect(keys(text, 7) == [text])
    }

    @Test(arguments: [(120.0, true), (108.0, false)])
    func hitUsesTheDaysOwnTarget(logged: Double, isHit: Bool) {
        let result = summary([record("2026-06-10", logged, target: 132)], firstUse: "2026-06-10")
        #expect(result.days.map(\.isHit) == [isHit])
        #expect(result.hitCount == (isHit ? 1 : 0))
    }

    @Test func mixedBottleSizesShareTheCurrentUnit() {
        let records = [
            record("2026-06-09", 96, target: 108, bottle: 24),
            record("2026-06-10", 128, target: 160, bottle: 40)
        ]
        let result = summary(records, firstUse: "2026-06-09", bottle: 32)
        #expect(result.days.map(\.bottles) == [3, 4])
        #expect(result.days.map(\.isHit) == [true, false])
        #expect(result.averageBottles == 3.5)
    }

    @Test func missingMiddleDayCountsAsZero() {
        let result = summary([record("2026-06-10", 96), record("2026-06-08", 48)], firstUse: "2026-06-08")
        #expect(result.days.map(\.id) == ["2026-06-08", "2026-06-09", "2026-06-10"])
        #expect(result.days.map(\.bottles) == [2, 0, 4])
        #expect(result.days.map(\.isHit) == [false, false, true])
        #expect(result.days.map(\.isToday) == [false, false, true])
        #expect(result.averageBottles == 2)
        #expect(result.hitCount == 1)
    }

    @Test func coversSevenDaysAndIgnoresOtherRecords() {
        let records = [record("2026-06-03", 240), record("2026-06-11", 240), record("2026-06-04", 168)]
        let result = summary(records, firstUse: "2026-01-01")
        #expect(result.days.count == 7)
        #expect(result.days.first?.id == "2026-06-04")
        #expect(result.days.last?.id == "2026-06-10")
        #expect(result.averageBottles == 1)
        #expect(result.hitCount == 1)
    }

    @Test(arguments: [String?.none, "2026-06-10", "2026-06-12"])
    func onlyTodayWithoutEarlierUse(firstUse: String?) {
        let result = summary([record("2026-06-09", 96)], firstUse: firstUse)
        #expect(result.days.map(\.id) == ["2026-06-10"])
        #expect(result.averageBottles == 0)
        #expect(result.hitCount == 0)
    }
}
