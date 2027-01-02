import FillCore
import Foundation

enum Format {
    /// At most one decimal, no trailing ".0".
    static func number(_ value: Double) -> String {
        value.formatted(
            .number.precision(.fractionLength(0...1)).grouping(.never).locale(Locale(identifier: "en_US"))
        )
    }

    static func ounces(_ value: Double) -> String {
        number(value.rounded())
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func drink(bottles: Double, ounces value: Double, metric: Bool = false, spoken: Bool = false) -> String {
        "+\(number(bottles)) btl (\(amount(value, metric: metric, spoken: spoken)))"
    }

    static func source(_ source: LogSource) -> String {
        switch source {
        case .app: "App"
        case .widget: "Widget"
        case .liveActivity: "Live Activity"
        case .nfc: "NFC Tag"
        case .notification: "Notification"
        case .shortcut: "Shortcut"
        case .alarm: "Alarm"
        }
    }
}

/// Amounts are stored in pounds and US fluid ounces; metric is only how they are shown and typed.
extension Format {
    static func unit(metric: Bool, spoken: Bool = false) -> String {
        if metric { return spoken ? "milliliters" : "mL" }
        return spoken ? "ounces" : "oz"
    }

    /// Whole ounces or milliliters, without the unit.
    static func volume(_ value: Double, metric: Bool) -> String {
        ounces(metric ? Units.milliliters(fromOunces: value) : value)
    }

    static func amount(_ value: Double, metric: Bool, spoken: Bool = false) -> String {
        "\(volume(value, metric: metric)) \(unit(metric: metric, spoken: spoken))"
    }

    /// What an input shows for a stored weight.
    static func weightField(_ pounds: Double, metric: Bool) -> String {
        number(metric ? Units.kilograms(fromPounds: pounds) : pounds)
    }

    /// What an input shows for a stored volume.
    static func volumeField(_ value: Double, metric: Bool) -> String {
        number(metric ? Units.milliliters(fromOunces: value).rounded() : value)
    }

    /// Pounds after a field reads `text`. Text that still shows `pounds` keeps it exactly, so nothing drifts.
    /// Unreadable text becomes 0, which validation rejects.
    static func storedPounds(_ text: String, keeping pounds: Double, metric: Bool) -> Double {
        if text == weightField(pounds, metric: metric) { return pounds }
        let value = parse(text) ?? 0
        return metric ? Units.pounds(fromKilograms: value) : value
    }

    /// Like `storedPounds`, for ounces.
    static func storedOunces(_ text: String, keeping value: Double, metric: Bool) -> Double {
        if text == volumeField(value, metric: metric) { return value }
        return typedOunces(text, metric: metric) ?? 0
    }

    static func typedOunces(_ text: String, metric: Bool) -> Double? {
        parse(text).map { metric ? Units.ounces(fromMilliliters: $0) : $0 }
    }

    /// Limits round inward, so every value a message calls allowed passes validation.
    static func weightLimits(_ pounds: ClosedRange<Double>, metric: Bool) -> String {
        guard metric else { return "\(number(pounds.lowerBound)) to \(number(pounds.upperBound))" }
        let low = (Units.kilograms(fromPounds: pounds.lowerBound) * 10).rounded(.up) / 10
        let high = (Units.kilograms(fromPounds: pounds.upperBound) * 10).rounded(.down) / 10
        return "\(number(low)) to \(number(high))"
    }

    static func volumeLimits(_ limits: ClosedRange<Double>, metric: Bool) -> String {
        guard metric else { return "\(number(limits.lowerBound)) to \(number(limits.upperBound))" }
        let low = Units.milliliters(fromOunces: limits.lowerBound).rounded(.up)
        return "\(number(low)) to \(volumeCeiling(limits.upperBound, metric: true))"
    }

    static func volumeCeiling(_ value: Double, metric: Bool) -> String {
        number(metric ? Units.milliliters(fromOunces: value).rounded(.down) : value)
    }

    private static func parse(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0.isFinite ? $0 : nil }
    }
}

/// Shared with the widgets.
extension PaceStatus {
    var word: String {
        switch self {
        case .goalMet: "Goal reached!"
        case .quietWindow: "Quiet window"
        case .muted: "Muted"
        case .behindPace: "Behind pace"
        case .ahead: "Ahead"
        case .onPace: "On pace"
        }
    }
}

struct PaceCopy: Equatable {
    let title: String
    let subtitle: String
    /// Times only, such as "Then 12:06 PM, 2:18 PM".
    let later: String?

    init(
        status: PaceStatus,
        delta: Double,
        nextNudge: Date?,
        laterNudges: [Date] = [],
        mutedUntil: Date?,
        cutoff: Date,
        notificationsOff: Bool
    ) {
        let off = "Notifications are off"
        let next: String
        if let nextNudge, nextNudge < cutoff {
            next = "Next nudge around \(Format.time(nextNudge))"
        } else {
            next = "No more nudges today"
        }
        let pending = notificationsOff ? off : next
        let isListed = !notificationsOff && [.behindPace, .ahead, .onPace].contains(status) && !laterNudges.isEmpty
        later = isListed ? "Then \(laterNudges.map(Format.time).joined(separator: ", "))" : nil

        switch status {
        case .goalMet:
            title = status.word
            subtitle = "No more nudges today"
        case .quietWindow:
            title = status.word
            subtitle = notificationsOff ? off : "No nudges until morning"
        case .muted:
            title = status.word
            if notificationsOff {
                subtitle = off
            } else if let mutedUntil, mutedUntil < cutoff {
                subtitle = "Nudges resume at \(Format.time(mutedUntil))"
            } else {
                subtitle = "No more nudges today"
            }
        case .behindPace:
            title = "\(status.word) (\(Format.number(abs(delta))) btl)"
            subtitle = pending
        case .ahead:
            title = "\(status.word) (+\(Format.number(abs(delta))) btl)"
            subtitle = pending
        case .onPace:
            title = status.word
            subtitle = pending
        }
    }
}
