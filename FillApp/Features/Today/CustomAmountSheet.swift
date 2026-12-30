import SwiftUI

struct CustomAmountSheet: View {
    let onAdd: (Double) -> Void
    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @FocusState var isTyping: Bool

    private var ounces: Double? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")),
              (1...128).contains(value) else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    TextField("Ounces (1 to 128)", text: $text)
                        .keyboardType(.decimalPad)
                        .focused($isTyping)
                        .padding(.horizontal, Spacing.medium)
                        .frame(minHeight: Style.target)
                        .background(Style.field, in: RoundedRectangle(cornerRadius: Style.radius))
                        .accessibilityLabel("Ounces, 1 to 128")
                        .accessibilityIdentifier("custom.field")
                    FieldError(message: text.isEmpty || ounces != nil ? nil : "Enter 1 to 128 oz.")
                    Button {
                        guard let ounces else { return }
                        onAdd(ounces)
                        dismiss()
                    } label: {
                        Text("Add").frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(ounces == nil)
                    .accessibilityIdentifier("custom.add")
                }
                .padding(Spacing.large)
            }
            .navigationTitle("Custom amount")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { isTyping = true }
        }
        .presentationDetents([.medium, .large])
    }
}
