import SwiftUI

/// Titled numeric input with its inline error.
struct NumberField: View {
    let title: String
    @Binding var text: String
    let keyboard: UIKeyboardType
    let identifier: String
    let isTyping: FocusState<Bool>.Binding
    var spokenTitle: String?
    var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text(title).font(.subheadline).accessibilityHidden(true)
            TextField(title, text: $text)
                .keyboardType(keyboard)
                .focused(isTyping)
                .padding(.horizontal, Spacing.medium)
                .frame(minHeight: Style.target)
                .background(Style.field, in: RoundedRectangle(cornerRadius: Style.radius))
                .accessibilityLabel(spokenTitle ?? title)
                .accessibilityIdentifier(identifier)
            FieldError(message: error)
        }
    }
}
