import FillCore
import Foundation

/// Text for the Week tab.
enum WeekCopy {
    static func weekday(_ key: DayKey, isToday: Bool, short: Bool) -> String {
        if isToday { return "Today" }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let parts = key.rawValue.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        else { return key.rawValue }
        let style = Date.FormatStyle(locale: Locale(identifier: "en_US"), calendar: calendar, timeZone: .gmt)
        return date.formatted(style.weekday(short ? .abbreviated : .wide))
    }

    static func bottles(_ value: Double) -> String {
        let number = Format.number(value)
        return number == "1" ? "1 bottle" : "\(number) bottles"
    }

    static func barLabel(_ day: WeekDay) -> String {
        let name = weekday(day.dayKey, isToday: day.isToday, short: false)
        let result = day.isHit ? "goal hit" : "goal not hit"
        return "\(name), \(bottles(day.bottles)), \(result)"
    }
}
