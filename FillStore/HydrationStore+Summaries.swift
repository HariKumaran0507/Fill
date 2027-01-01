import FillCore
import Foundation
import SwiftData

/// What a widget shows from `date` on.
struct WidgetState: Codable, Equatable, Sendable {
    let date: Date
    let loggedBottles: Double
    let targetBottles: Double
    let bottleOz: Double
    let status: PaceStatus
    /// 0...1 of the target.
    let fraction: Double
}

// MARK: - Read-only summaries

extension HydrationStore {
    /// The last 7 dates. Past days use their frozen snapshots; today uses live values.
    func week() throws -> WeekSummary {
        try read { context -> WeekSummary in
            let state = try load(context, inserting: false)
            let today = state.window.dayKey
            let keys = WeekSummary.dayKeys(endingAt: today, count: 7).map(\.rawValue)
            let days = try context.fetch(
                FetchDescriptor<DayContext>(predicate: #Predicate { keys.contains($0.dayKey) })
            )
            let logs = try context.fetch(
                FetchDescriptor<DrinkLog>(predicate: #Predicate { keys.contains($0.dayKey) })
            )
            let logged = logs.reduce(into: [String: Double]()) { $0[$1.dayKey, default: 0] += $1.ouncesSnapshot }
            var records = days.filter { $0.dayKey != today.rawValue }.map {
                DayRecord(
                    dayKey: DayKey(rawValue: $0.dayKey),
                    loggedOz: logged[$0.dayKey] ?? 0,
                    targetOz: $0.targetOzSnapshot,
                    bottleOz: $0.bottleOzSnapshot
                )
            }
            let target = state.target
            records.append(DayRecord(
                dayKey: today,
                loggedOz: logged[today.rawValue] ?? 0,
                targetOz: target.oz,
                bottleOz: target.bottleOz
            ))
            return WeekSummary(
                records: records,
                today: today,
                firstUse: try firstUse(context),
                currentBottleOz: state.profile.bottleSizeOz
            )
        }
    }

    /// The widget timeline, or nil before setup is done. Never inserts or saves: widgets only read.
    /// It ends as the next day starts, or as that day ends with `throughTomorrow`.
    func widgetEntries(throughTomorrow: Bool = false) throws -> [WidgetState]? {
        try read { context -> [WidgetState]? in
            guard try storedProfile(context)?.hasCompletedOnboarding == true else { return nil }
            let input = planInput(try load(context, inserting: false))
            var dates = WidgetTimeline.dates(
                now: input.now,
                window: input.window,
                target: input.target,
                logs: input.logs,
                mutedUntil: input.mutedUntil
            )
            if throughTomorrow {
                dates += WidgetTimeline.dates(
                    now: input.tomorrowWindow.start,
                    window: input.tomorrowWindow,
                    target: input.tomorrowTarget,
                    logs: [],
                    mutedUntil: nil
                ).dropFirst()
            }
            return dates.map { date in
                let isTomorrow = date >= input.window.end
                let target = isTomorrow ? input.tomorrowTarget : input.target
                let pace = HydrationEngine.pace(
                    logs: isTomorrow ? [] : input.logs,
                    target: target,
                    window: isTomorrow ? input.tomorrowWindow : input.window,
                    mutedUntil: isTomorrow ? nil : input.mutedUntil,
                    now: date
                )
                return WidgetState(
                    date: date,
                    loggedBottles: pace.loggedBottles,
                    targetBottles: target.bottles,
                    bottleOz: target.bottleOz,
                    status: pace.status,
                    fraction: min(max(pace.loggedBottles / target.bottles, 0), 1)
                )
            }
        }
    }

    /// Logs since `recentStart(days:)`, oldest first. Selected by time, not day key: a travel or schedule
    /// change can leave a stored key on the other side of that start, and Health would drop the drink.
    func recentDrinks(days: Int) throws -> [LoggedDrink] {
        let start = try recentStart(days: days)
        return try read { context -> [LoggedDrink] in
            let logs = FetchDescriptor<DrinkLog>(
                predicate: #Predicate { $0.timestamp >= start },
                sortBy: [SortDescriptor(\.timestamp)]
            )
            return try context.fetch(logs).map(\.drink)
        }
    }

    /// When the oldest of the last `days` days began.
    func recentStart(days: Int) throws -> Date {
        try read { context -> Date in
            let state = try load(context, inserting: false)
            var window = state.window
            for _ in 1..<max(days, 1) {
                window = HydrationEngine.window(
                    for: window.start.addingTimeInterval(-1),
                    schedule: state.profile.schedule,
                    calendar: state.calendar
                )
            }
            return window.start
        }
    }

    private func firstUse(_ context: ModelContext) throws -> DayKey? {
        var days = FetchDescriptor<DayContext>(sortBy: [SortDescriptor(\.dayKey)])
        days.fetchLimit = 1
        var logs = FetchDescriptor<DrinkLog>(sortBy: [SortDescriptor(\.dayKey)])
        logs.fetchLimit = 1
        let keys = [try context.fetch(days).first?.dayKey, try context.fetch(logs).first?.dayKey]
        return keys.compactMap { $0 }.min().map { DayKey(rawValue: $0) }
    }
}
