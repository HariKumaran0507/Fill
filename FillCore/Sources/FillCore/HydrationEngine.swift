import Foundation

public struct HydrationEngine {
    static let paceTolerance = 0.35
    static let bottleTolerance = 0.01

    public static func window(for now: Date, schedule: Schedule, calendar local: Calendar) -> DayWindow {
        // Day keys are Gregorian, whatever calendar the iPhone shows.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = local.timeZone
        let wakeMinutes = schedule.wakeMinutes
        let sleepMinutes = schedule.sleepMinutes
        let overnight = sleepMinutes <= wakeMinutes
        let rollover = overnight ? (sleepMinutes + wakeMinutes) / 2 : 0
        // Noon is safe for day arithmetic: daylight-saving changes never remove it.
        let today = wallClock(on: now, minutes: 720, calendar: calendar)
        var day = today
        if wallClock(on: today, minutes: rollover, calendar: calendar) > now {
            day = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        }
        let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        let wake = wallClock(on: day, minutes: wakeMinutes, calendar: calendar)
        let sleep = wallClock(on: overnight ? next : day, minutes: sleepMinutes, calendar: calendar)
        let buffered = sleep.addingTimeInterval(-Double(schedule.cutoffBufferMinutes) * 60)
        return DayWindow(
            dayKey: dayKey(of: day, calendar: calendar),
            start: wallClock(on: day, minutes: rollover, calendar: calendar),
            wake: wake,
            cutoffStart: max(wake.addingTimeInterval(3600), buffered),
            sleep: sleep,
            end: wallClock(on: next, minutes: rollover, calendar: calendar)
        )
    }

    private static func wallClock(on day: Date, minutes: Int, calendar: Calendar) -> Date {
        var parts = calendar.dateComponents([.era, .year, .month, .day], from: day)
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        return calendar.date(from: parts) ?? day
    }

    private static func dayKey(of day: Date, calendar: Calendar) -> DayKey {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        let text = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return DayKey(rawValue: text)
    }

    public static func target(profile: Profile, modifiers: DayModifiers, dayKey: DayKey) -> Target {
        let bottleOz = profile.bottleOz
        var raw = profile.manualTargetOverrideOz ?? baselineOz(profile: profile, dayKey: dayKey)
        if modifiers.workout { raw += bottleOz }
        if modifiers.heat { raw += 0.5 * bottleOz }
        if modifiers.alcoholLastNight { raw += 0.75 * bottleOz }
        if modifiers.drinkingToday { raw += 0.5 * bottleOz }
        let bottles = max(2, (raw / bottleOz * 2).rounded() / 2)
        return Target(rawOz: raw, bottles: bottles, bottleOz: bottleOz)
    }

    private static func baselineOz(profile: Profile, dayKey: DayKey) -> Double {
        var ounces = (profile.weightLbs * 0.53).rounded()
        if profile.isOnCreatine { ounces += 12 }
        if profile.creatineLoadingDays?.contains(dayKey) == true { ounces += 24 }
        if profile.isHighProtein { ounces += 8 }
        return ounces
    }

    public static func pace(
        logs: [LogEntry],
        target: Target,
        window: DayWindow,
        mutedUntil: Date?,
        now: Date
    ) -> Pace {
        let loggedOz = logs.reduce(0) { $0 + $1.ounces }
        let logged = loggedOz / target.bottleOz
        let expected = expectedBottles(at: now, window: window, target: target)
        let delta = logged - expected
        let remaining = max(0, target.bottles - logged)
        let isMuted = mutedUntil.map { now < $0 } ?? false
        let status: PaceStatus
        if remaining <= bottleTolerance {
            status = .goalMet
        } else if now >= window.cutoffStart {
            status = .quietWindow
        } else if isMuted {
            status = .muted
        } else {
            status = paceStatus(delta: delta)
        }
        return Pace(
            status: status,
            loggedOz: loggedOz,
            loggedBottles: logged,
            expectedBottles: expected,
            deltaBottles: delta,
            remainingBottles: remaining,
            remainingMinutes: max(0, window.cutoffStart.timeIntervalSince(now) / 60)
        )
    }

    static func expectedBottles(at date: Date, window: DayWindow, target: Target) -> Double {
        let span = window.cutoffStart.timeIntervalSince(window.wake)
        let elapsed = min(max(date.timeIntervalSince(window.wake), 0), span)
        return elapsed / span * target.bottles
    }

    private static func paceStatus(delta: Double) -> PaceStatus {
        if delta < -paceTolerance { return .behindPace }
        return delta > paceTolerance ? .ahead : .onPace
    }

    public static func muteEnd(now: Date, window: DayWindow) -> Date? {
        guard now < window.cutoffStart else { return nil }
        return min(now.addingTimeInterval(7200), window.cutoffStart)
    }

    public static func isHit(loggedOz: Double, targetOz: Double, bottleOz: Double) -> Bool {
        loggedOz >= targetOz - 0.5 * bottleOz - 0.000_001
    }

    public static func edits(tappingSlot: Int, logs: [LogEntry], target: Target) -> [LogEdit] {
        guard tappingSlot >= 1, tappingSlot <= Int(target.bottles.rounded(.up)) else { return [] }
        let current = logs.reduce(0) { $0 + $1.ounces } / target.bottleOz
        let value = min(Double(tappingSlot), target.bottles)
        if value > current + bottleTolerance {
            let added = value - current
            return [.add(bottles: added, ounces: added * target.bottleOz)]
        }
        let isEqual = value >= current - bottleTolerance
        let goal = isEqual ? min(Double(tappingSlot - 1), target.bottles) : value
        return trim(logs, ounces: (current - goal) * target.bottleOz, slack: bottleTolerance * target.bottleOz)
    }

    private static func trim(_ logs: [LogEntry], ounces: Double, slack: Double) -> [LogEdit] {
        var excess = ounces
        var result: [LogEdit] = []
        for log in logs.sorted(by: { $0.timestamp > $1.timestamp }) {
            guard excess > slack else { break }
            if log.ounces <= excess + slack {
                result.append(.delete(id: log.id))
            } else {
                let kept = log.ounces - excess
                result.append(.resize(id: log.id, bottles: log.bottles * kept / log.ounces, ounces: kept))
            }
            excess -= log.ounces
        }
        return result
    }
}
