import Foundation

public enum WidgetTimeline {
    /// When a widget must redraw: `now`, half-hourly ticks, every status change, and rollover.
    public static func dates(
        now: Date,
        window: DayWindow,
        target: Target,
        logs: [LogEntry],
        mutedUntil: Date?
    ) -> [Date] {
        guard now < window.end else { return [now] }
        func status(_ date: Date) -> PaceStatus {
            HydrationEngine.pace(logs: logs, target: target, window: window, mutedUntil: mutedUntil, now: date).status
        }
        var shown = status(now)
        guard shown != .goalMet else { return [now, window.end] }

        var result: Set<Date> = [now]
        var tick = now.addingTimeInterval(1800)
        while tick < window.cutoffStart {
            result.insert(tick)
            tick = tick.addingTimeInterval(1800)
        }

        // Status changes at a known instant: the end of a mute and the cutoff.
        let muteEnd = mutedUntil.flatMap { $0 < window.cutoffStart ? $0 : nil }
        var exact = [muteEnd, window.cutoffStart].compactMap { $0 }.filter { $0 > now && $0 < window.end }
        result.formUnion(exact)

        // Pace changes: asking pace() minute by minute keeps the widget and the engine in agreement.
        let next = (now.timeIntervalSinceReferenceDate / 60).rounded(.down) + 1
        var minute = Date(timeIntervalSinceReferenceDate: next * 60)
        while minute < window.end {
            while let instant = exact.first, instant <= minute {
                shown = status(instant)
                exact.removeFirst()
            }
            let current = status(minute)
            if current != shown {
                result.insert(minute)
                shown = current
            }
            minute = minute.addingTimeInterval(60)
        }
        return result.sorted() + [window.end]
    }
}
