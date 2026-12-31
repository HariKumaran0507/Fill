import SwiftUI

/// One option of a small set, marked by a tick as well as colour.
struct ChoiceButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.tiny) {
                if isSelected {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(title)
            }
            .frame(maxWidth: .infinity, minHeight: Style.target)
            .background(
                isSelected ? Color.accentColor.opacity(0.25) : Style.field,
                in: RoundedRectangle(cornerRadius: Style.radius)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
