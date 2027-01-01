import FillCore
import Foundation
import Testing

struct DayWindowTests {
    private func window(
        _ now: Date,
        wake: Int = 450,
        sleep: Int = 1410,
        buffer: Int = 90,
        calendar: Calendar = Fix.calendar()
    ) -> DayWindow {
        let schedule = Fix.schedule(wake: wake, sleep: sleep, buffer: buffer)
        return HydrationEngine.window(for: now, schedule: schedule, calendar: calendar)
    }

    /// Checks one 5.2 row for the day 2026-06-15, plus both sides of the next rollover.
    private func checkRow(wake: Int, sleep: Int, cutoff: Date, sleepDate: Date, rollover: Int) {
        let midnight = Fix.june(15, 0)
        let wakeDate = midnight.addingTimeInterval(Double(wake) * 60)
        let start = midnight.addingTimeInterval(Double(rollover) * 60)
        let end = start.addingTimeInterval(86400)
        let result = window(wakeDate.addingTimeInterval(3600), wake: wake, sleep: sleep)
        #expect(result.dayKey == Fix.key("2026-06-15"))
        #expect(result.wake == wakeDate)
        #expect(result.cutoffStart == cutoff)
        #expect(result.sleep == sleepDate)
        #expect(result.start == start)
        #expect(result.end == end)
        let before = window(end.addingTimeInterval(-1), wake: wake, sleep: sleep)
        #expect(before.dayKey == Fix.key("2026-06-15"))
        let after = window(end, wake: wake, sleep: sleep)
        #expect(after.dayKey == Fix.key("2026-06-16"))
        #expect(after.start == end)
    }

    @Test func defaultSchedule() {
        checkRow(wake: 450, sleep: 1410, cutoff: Fix.june(15, 22), sleepDate: Fix.june(15, 23, 30), rollover: 0)
    }

    @Test func midnightBedtime() {
        checkRow(wake: 450, sleep: 0, cutoff: Fix.june(15, 22, 30), sleepDate: Fix.june(16, 0), rollover: 225)
    }

    @Test func oneAmBedtime() {
        checkRow(wake: 540, sleep: 60, cutoff: Fix.june(15, 23, 30), sleepDate: Fix.june(16, 1), rollover: 300)
    }

    @Test func threeAmBedtime() {
        checkRow(wake: 600, sleep: 180, cutoff: Fix.june(16, 1, 30), sleepDate: Fix.june(16, 3), rollover: 390)
    }

    @Test func nightShift() {
        checkRow(wake: 1320, sleep: 840, cutoff: Fix.june(16, 12, 30), sleepDate: Fix.june(16, 14), rollover: 1080)
    }

    @Test func halfPastMidnightBelongsToPreviousDayWhenOvernight() {
        let result = window(Fix.june(16, 0, 30), wake: 540, sleep: 60)
        #expect(result.dayKey == Fix.key("2026-06-15"))
    }

    @Test func halfPastMidnightIsNewDayOtherwise() {
        let result = window(Fix.june(16, 0, 30))
        #expect(result.dayKey == Fix.key("2026-06-16"))
    }

    @Test func cutoffNeverEarlierThanOneHourAfterWake() {
        let result = window(Fix.june(15, 8), sleep: 600, buffer: 180)
        #expect(result.cutoffStart == Fix.june(15, 8, 30))
    }

    private func checkNewYork(month: Int, day: Int, hours: Double, key: String) {
        let calendar = Fix.calendar("America/New_York")
        let noon = Fix.date(2026, month, day, 12, in: calendar)
        let result = window(noon, calendar: calendar)
        #expect(result.dayKey == Fix.key(key))
        #expect(result.wake == Fix.date(2026, month, day, 7, 30, in: calendar))
        #expect(result.cutoffStart == Fix.date(2026, month, day, 22, in: calendar))
        #expect(result.end.timeIntervalSince(result.start) == hours * 3600)
    }

    @Test func springForwardKeepsWallClockTimes() {
        checkNewYork(month: 3, day: 8, hours: 23, key: "2026-03-08")
    }

    @Test func fallBackKeepsWallClockTimes() {
        checkNewYork(month: 11, day: 1, hours: 25, key: "2026-11-01")
    }

    @Test func timeZoneDecidesLocalDate() {
        let instant = Fix.june(15, 1)
        let newYork = window(instant, calendar: Fix.calendar("America/New_York"))
        #expect(newYork.dayKey == Fix.key("2026-06-14"))
        #expect(window(instant).dayKey == Fix.key("2026-06-15"))
    }

    @Test func dayKeysAreGregorianWhateverThePhoneUses() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = .gmt
        let now = Fix.date(2028, 2, 29, 12)
        #expect(window(now, calendar: buddhist) == window(now))
        #expect(window(now, calendar: buddhist).dayKey.rawValue == "2028-02-29")
    }
}
