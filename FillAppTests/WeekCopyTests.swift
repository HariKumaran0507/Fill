import FillCore
import Testing
@testable import Fill

@Test func weekdaysComeFromTheDayKey() {
    let key = DayKey(rawValue: "2026-03-09")
    #expect(WeekCopy.weekday(key, isToday: false, short: false) == "Monday")
    #expect(WeekCopy.weekday(key, isToday: false, short: true) == "Mon")
    #expect(WeekCopy.weekday(key, isToday: true, short: true) == "Today")
}

@Test func barLabelsSayDayAmountAndResult() {
    let hit = WeekDay(dayKey: DayKey(rawValue: "2026-03-09"), bottles: 4, isHit: true, isToday: false)
    #expect(WeekCopy.barLabel(hit) == "Monday, 4 bottles, goal hit")
    let missed = WeekDay(dayKey: DayKey(rawValue: "2026-03-10"), bottles: 1, isHit: false, isToday: true)
    #expect(WeekCopy.barLabel(missed) == "Today, 1 bottle, goal not hit")
}
