import FillCore
import SwiftUI

extension PaceStatus {
    var symbol: String {
        switch self {
        case .goalMet: "checkmark.seal.fill"
        case .quietWindow: "moon.fill"
        case .muted: "bell.slash.fill"
        case .behindPace: "exclamationmark.triangle.fill"
        case .ahead: "arrow.up.circle.fill"
        case .onPace: "checkmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .goalMet: .green
        case .behindPace: .orange
        case .quietWindow, .muted: .secondary
        case .ahead, .onPace: .accentColor
        }
    }
}

extension WidgetState {
    var count: String {
        "\(Format.number(loggedBottles)) / \(Format.number(targetBottles)) btl"
    }

    var spoken: String {
        "\(Format.number(loggedBottles)) of \(Format.number(targetBottles)) bottles. \(status.word)"
    }
}
