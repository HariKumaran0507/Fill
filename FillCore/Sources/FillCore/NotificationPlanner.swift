import Foundation

public struct NotificationPlanner {
    /// Pending nudges allowed besides tomorrow's anchor.
    private static let pendingLimit = 6

    public static func plan(_ input: PlanInput) -> [PlannedNudge] {
        let today = Array(sequence(input).prefix(pendingLimit))
        var tomorrow = input
        tomorrow.now = input.tomorrowWindow.start
        tomorrow.window = input.tomorrowWindow
        tomorrow.target = input.tomorrowTarget
        tomorrow.logs = []
        tomorrow.history = []
        tomorrow.mutedUntil = nil
        return today + sequence(tomorrow).prefix(pendingLimit + 1 - today.count)
    }

    /// Every nudge left in `input.window`, in order.
    private static func sequence(_ input: PlanInput) -> [PlannedNudge] {
        let logged = input.logs.reduce(0) { $0 + $1.ounces } / input.target.bottleOz
        let remaining = input.target.bottles - logged
        guard remaining > HydrationEngine.bottleTolerance else { return [] }
        let cutoff = input.window.cutoffStart
        let allowed = max(
            input.now.addingTimeInterval(1200),
            input.window.wake.addingTimeInterval(1800),
            input.mutedUntil ?? .distantPast
        )
        // nil when the day can no longer fall behind pace.
        let earliest = crossing(window: input.window, target: input.target, logged: logged).map { max(allowed, $0) }
        var nudge = opening(input, remaining: remaining, allowed: allowed, earliest: earliest)
        var result: [PlannedNudge] = []
        while let current = nudge, current.fireDate < cutoff {
            result.append(current)
            nudge = following(current, earliest: earliest, cutoff: cutoff, remaining: remaining)
        }
        return result
    }

    private static func opening(
        _ input: PlanInput,
        remaining: Double,
        allowed: Date,
        earliest: Date?
    ) -> PlannedNudge? {
        // A log or the end of a mute starts a new dry spell. Undoing that log brings the old one back.
        let spellStart = max(input.logs.map(\.timestamp).max() ?? .distantPast, input.mutedUntil ?? .distantPast)
        let delivered = input.history.filter { $0.fireDate <= input.now && $0.fireDate >= spellStart }
            .max { $0.fireDate < $1.fireDate }
        let cutoff = input.window.cutoffStart
        if let delivered {
            return following(delivered, earliest: earliest, cutoff: cutoff, remaining: remaining)
        }
        if input.logs.isEmpty && input.now < input.window.wake.addingTimeInterval(1800) {
            return PlannedNudge(fireDate: roundedUp(allowed), ordinal: .first, isAnchor: true)
        }
        guard let earliest else { return nil }
        let lastLog = input.logs.map(\.timestamp).max() ?? input.window.wake
        let due = lastLog.addingTimeInterval(interval(at: input.now, cutoff: cutoff, remaining: remaining))
        return PlannedNudge(fireDate: roundedUp(max(due, earliest)), ordinal: .first, isAnchor: false)
    }

    private static func following(
        _ previous: PlannedNudge,
        earliest: Date?,
        cutoff: Date,
        remaining: Double
    ) -> PlannedNudge? {
        guard let earliest else { return nil }
        let isFirst = previous.ordinal == .first
        let gap = isFirst ? 1800 : interval(at: previous.fireDate, cutoff: cutoff, remaining: remaining)
        let fireDate = roundedUp(max(previous.fireDate.addingTimeInterval(gap), earliest))
        return PlannedNudge(fireDate: fireDate, ordinal: isFirst ? .followUp : .first, isAnchor: false)
    }

    /// Seconds between pace slots, in whole minutes.
    private static func interval(at date: Date, cutoff: Date, remaining: Double) -> TimeInterval {
        let minutes = cutoff.timeIntervalSince(date) / 60 / remaining
        return min(max(minutes, 30), 180).rounded() * 60
    }

    /// First whole minute that is behind pace.
    private static func crossing(window: DayWindow, target: Target, logged: Double) -> Date? {
        func isBehind(_ date: Date) -> Bool {
            let expected = HydrationEngine.expectedBottles(at: date, window: window, target: target)
            return logged - expected < -HydrationEngine.paceTolerance
        }
        guard isBehind(window.cutoffStart) else { return nil }
        let share = (logged + HydrationEngine.paceTolerance) / target.bottles
        let span = window.cutoffStart.timeIntervalSince(window.wake)
        let solved = window.wake.addingTimeInterval(share * span).timeIntervalSinceReferenceDate
        var minute = Date(timeIntervalSinceReferenceDate: (solved / 60).rounded(.down) * 60)
        // At most two steps: settles the boundary with the same arithmetic as pace().
        while !isBehind(minute) {
            minute = minute.addingTimeInterval(60)
        }
        return minute
    }

    private static func roundedUp(_ date: Date) -> Date {
        let minutes = (date.timeIntervalSinceReferenceDate / 60).rounded(.up)
        return Date(timeIntervalSinceReferenceDate: minutes * 60)
    }
}
