import SwiftUI
import UIKit

enum Spacing {
    static let tiny: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let huge: CGFloat = 24
}

enum Style {
    static let radius: CGFloat = 12
    static let target: CGFloat = 44
    static var screen: Color { Color(uiColor: .systemGroupedBackground) }
    static var card: Color { Color(uiColor: .secondarySystemGroupedBackground) }
    static var field: Color { Color(uiColor: .tertiarySystemFill) }
}

extension View {
    func card() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.large)
            .background(Style.card, in: RoundedRectangle(cornerRadius: Style.radius))
    }
}

/// Horizontal row that becomes a column at accessibility text sizes.
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) var typeSize
    var spacing = Spacing.small
    @ViewBuilder let content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

/// Inline validation message; renders nothing when there is no error.
struct FieldError: View {
    let message: String?

    var body: some View {
        if let message {
            Label {
                Text(message).foregroundStyle(.primary)
            } icon: {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
            }
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
