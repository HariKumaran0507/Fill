import FillCore
import Foundation

enum NudgeCopy {
    /// Nudges past today's window describe tomorrow, with nothing logged.
    static func request(for nudge: PlannedNudge, input: PlanInput, calendar: Calendar) -> NudgeRequest {
        let isTomorrow = nudge.fireDate >= input.window.end
        let window = isTomorrow ? input.tomorrowWindow : input.window
        let target = isTomorrow ? input.tomorrowTarget : input.target
        let pace = HydrationEngine.pace(
            logs: isTomorrow ? [] : input.logs,
            target: target,
            window: window,
            mutedUntil: nil,
            now: nudge.fireDate
        )
        if nudge.isAnchor {
            let body = "Today's goal is \(bottles(target.bottles)). Start with a few sips."
            return NudgeRequest(nudge: nudge, title: "Good morning", body: body)
        }
        switch nudge.ordinal {
        case .first:
            let body = "You're \(bottles(-pace.deltaBottles)) behind pace. Quick sip?"
            return NudgeRequest(nudge: nudge, title: "Time for a refill", body: body)
        case .followUp:
            let style = Date.FormatStyle(
                date: .omitted, time: .shortened, calendar: calendar, timeZone: calendar.timeZone
            )
            let body = "\(bottles(pace.remainingBottles)) left before \(window.cutoffStart.formatted(style))."
            return NudgeRequest(nudge: nudge, title: "Still behind pace", body: body)
        }
    }

    /// The copy is English, so the number uses an English decimal point.
    private static func bottles(_ value: Double) -> String {
        let style = FloatingPointFormatStyle<Double>(locale: Locale(identifier: "en_US"))
            .precision(.fractionLength(0...1))
        let number = value.formatted(style)
        return number == "1" ? "1 bottle" : "\(number) bottles"
    }
}
