import Foundation

public struct HydrationEngine {
    // stub: implemented in phase 4
    public static func window(for now: Date, schedule: Schedule, calendar: Calendar) -> DayWindow {
        DayWindow(dayKey: DayKey(rawValue: ""), start: now, wake: now, cutoffStart: now, sleep: now, end: now)
    }

    // stub: implemented in phase 4
    public static func target(profile: Profile, modifiers: DayModifiers, dayKey: DayKey) -> Target {
        Target(rawOz: 0, bottles: 0, bottleOz: 0)
    }

    // stub: implemented in phase 4
    public static func pace(
        logs: [LogEntry],
        target: Target,
        window: DayWindow,
        mutedUntil: Date?,
        now: Date
    ) -> Pace {
        Pace(
            status: .onPace,
            loggedOz: 0,
            loggedBottles: 0,
            expectedBottles: 0,
            deltaBottles: 0,
            remainingBottles: 0,
            remainingMinutes: 0
        )
    }

    // stub: implemented in phase 4
    public static func muteEnd(now: Date, window: DayWindow) -> Date? {
        nil
    }

    // stub: implemented in phase 4
    public static func isHit(loggedOz: Double, targetOz: Double, bottleOz: Double) -> Bool {
        false
    }

    // stub: implemented in phase 4
    public static func edits(tappingSlot: Int, logs: [LogEntry], target: Target) -> [LogEdit] {
        []
    }
}
