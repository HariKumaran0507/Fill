import Foundation

public struct DayRecord: Equatable, Sendable {
    public var dayKey: DayKey
    public var loggedOz: Double
    public var targetOz: Double
    public var bottleOz: Double

    public init(dayKey: DayKey, loggedOz: Double, targetOz: Double, bottleOz: Double) {
        self.dayKey = dayKey
        self.loggedOz = loggedOz
        self.targetOz = targetOz
        self.bottleOz = bottleOz
    }
}

public struct WeekDay: Identifiable, Equatable, Sendable {
    public var dayKey: DayKey
    /// Logged ounces in bottles of the current size.
    public var bottles: Double
    public var isHit: Bool
    public var isToday: Bool
    public var id: String { dayKey.rawValue }

    public init(dayKey: DayKey, bottles: Double, isHit: Bool, isToday: Bool) {
        self.dayKey = dayKey
        self.bottles = bottles
        self.isHit = isHit
        self.isToday = isToday
    }
}

public struct WeekSummary: Equatable, Sendable {
    /// Oldest first; the last is today.
    public var days: [WeekDay]
    public var averageBottles: Double
    public var hitCount: Int

    public init(records: [DayRecord], today: DayKey, firstUse: DayKey?, currentBottleOz: Double) {
        let byKey = Dictionary(records.map { ($0.dayKey, $0) }, uniquingKeysWith: { first, _ in first })
        let earliest = firstUse ?? today
        let shown = Self.dayKeys(endingAt: today, count: 7).filter { $0 >= earliest || $0 == today }
        let result = shown.map { key -> WeekDay in
            let record = byKey[key]
            return WeekDay(
                dayKey: key,
                bottles: (record?.loggedOz ?? 0) / currentBottleOz,
                isHit: record.map {
                    HydrationEngine.isHit(loggedOz: $0.loggedOz, targetOz: $0.targetOz, bottleOz: $0.bottleOz)
                } ?? false,
                isToday: key == today
            )
        }
        days = result
        averageBottles = result.reduce(0) { $0 + $1.bottles } / Double(max(result.count, 1))
        hitCount = result.filter(\.isHit).count
    }

    /// Consecutive calendar dates ending at `today`, ascending; only `today` if it is not a date.
    public static func dayKeys(endingAt today: DayKey, count: Int) -> [DayKey] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let numbers = today.rawValue.split(separator: "-").compactMap { Int($0) }
        guard numbers.count == 3,
              let last = calendar.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2])),
              key(of: last, calendar: calendar) == today
        else { return [today] }
        return (0..<max(count, 0)).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: last).map { key(of: $0, calendar: calendar) }
        }
    }

    private static func key(of date: Date, calendar: Calendar) -> DayKey {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let text = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return DayKey(rawValue: text)
    }
}
