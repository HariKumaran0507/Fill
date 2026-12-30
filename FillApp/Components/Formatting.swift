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

    static func drink(bottles: Double, ounces value: Double) -> String {
        "+\(number(bottles)) btl (\(ounces(value)) oz)"
    }

    static func source(_ source: LogSource) -> String {
        switch source {
        case .app: "App"
        case .widget: "Widget"
        case .liveActivity: "Live Activity"
        case .nfc: "NFC Tag"
        case .notification: "Notification"
        case .shortcut: "Shortcut"
        }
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

    init(
        status: PaceStatus,
        delta: Double,
        nextNudge: Date?,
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
