import FillCore
import Foundation

enum Fix {
    static func calendar(_ zone: String = "UTC") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
        return calendar
    }

    /// Year, month, day, hour, minute in the given calendar.
    static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 0,
        _ minute: Int = 0,
        second: Int = 0,
        in calendar: Calendar = Fix.calendar()
    ) -> Date {
        let parts = DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second
        )
        return calendar.date(from: parts) ?? .distantPast
    }

    /// A time in June 2026 (UTC).
    static func june(_ day: Int, _ hour: Int, _ minute: Int = 0, second: Int = 0) -> Date {
        date(2026, 6, day, hour, minute, second: second)
    }

    static func key(_ text: String) -> DayKey {
        DayKey(rawValue: text)
    }

    static func schedule(wake: Int = 450, sleep: Int = 1410, buffer: Int = 90) -> Schedule {
        Schedule(wakeMinutes: wake, sleepMinutes: sleep, cutoffBufferMinutes: buffer)
    }

    static func profile(
        weight: Double = 180,
        bottle: Double = 24,
        override: Double? = nil,
        creatine: Bool = true,
        loading: ClosedRange<DayKey>? = nil,
        protein: Bool = false
    ) -> Profile {
        Profile(
            weightLbs: weight,
            bottleOz: bottle,
            age: 23,
            manualTargetOverrideOz: override,
            schedule: schedule(),
            isOnCreatine: creatine,
            creatineLoadingDays: loading,
            isHighProtein: protein
        )
    }

    static func target(_ bottles: Double = 4.5, bottle: Double = 24) -> Target {
        Target(rawOz: bottles * bottle, bottles: bottles, bottleOz: bottle)
    }

    static func log(_ timestamp: Date, _ bottles: Double = 1, bottle: Double = 24) -> LogEntry {
        LogEntry(id: UUID(), timestamp: timestamp, ounces: bottles * bottle, bottles: bottles)
    }

    /// A UTC window for a June 2026 day, built from design 5.2 without the engine.
    static func window(day: Int, schedule: Schedule = Fix.schedule()) -> DayWindow {
        let midnight = june(day, 0)
        let wake = schedule.wakeMinutes
        let sleep = schedule.sleepMinutes
        let overnight = sleep <= wake
        let rollover = overnight ? (sleep + wake) / 2 : 0
        let wakeDate = midnight.addingTimeInterval(Double(wake) * 60)
        let sleepDate = midnight.addingTimeInterval(Double(sleep + (overnight ? 1440 : 0)) * 60)
        let buffered = sleepDate.addingTimeInterval(-Double(schedule.cutoffBufferMinutes) * 60)
        let start = midnight.addingTimeInterval(Double(rollover) * 60)
        return DayWindow(
            dayKey: key("2026-06-\(day)"),
            start: start,
            wake: wakeDate,
            cutoffStart: max(wakeDate.addingTimeInterval(3600), buffered),
            sleep: sleepDate,
            end: start.addingTimeInterval(86400)
        )
    }
}
