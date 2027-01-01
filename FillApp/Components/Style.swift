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
    static var button: Color { Color(uiColor: .systemGray5) }
    /// The system secondary label is about 3.4:1 on a card, below the 4.5:1 minimum.
    static var secondaryText: Color { Color.primary.opacity(0.7) }
}

extension View {
    /// Keeps scrolled content from running into the clock.
    func statusBarBackdrop() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(.bar)
        }
    }

    func card() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.large)
            .background(Style.card, in: RoundedRectangle(cornerRadius: Style.radius))
    }
}

/// Full-width label for a prominent button. The dark mode accent is too light for white text.
struct ProminentLabel: View {
    @Environment(\.isEnabled) var isEnabled
    @Environment(\.colorScheme) var colorScheme
    let title: String

    var body: some View {
        Text(title)
            .frame(maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(isEnabled ? (colorScheme == .dark ? Color.black : Color.white) : Style.secondaryText)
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
