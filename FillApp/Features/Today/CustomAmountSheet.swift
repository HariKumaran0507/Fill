import SwiftUI

struct CustomAmountSheet: View {
    let metric: Bool
    let onAdd: (Double) -> Void
    @Environment(\.dismiss) var dismiss
    @State var text = ""
    @FocusState var isTyping: Bool

    private var ounces: Double? {
        guard let value = Format.typedOunces(text, metric: metric),
              (1...128).contains(value) else { return nil }
        return value
    }

    @ViewBuilder private var input: some View {
        let limits = Format.volumeLimits(1...128, metric: metric)
        let word = Format.unit(metric: metric, spoken: true).capitalized
        TextField("\(word) (\(limits))", text: $text)
            .keyboardType(.decimalPad)
            .focused($isTyping)
            .padding(.horizontal, Spacing.medium)
            .frame(minHeight: Style.target)
            .background(Style.field, in: RoundedRectangle(cornerRadius: Style.radius))
            .accessibilityLabel("\(word), \(limits)")
            .accessibilityIdentifier("custom.field")
        FieldError(
            message: text.isEmpty || ounces != nil ? nil : "Enter \(limits) \(Format.unit(metric: metric))."
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    input
                    Button {
                        guard let ounces else { return }
                        onAdd(ounces)
                        dismiss()
                    } label: {
                        ProminentLabel(title: "Add")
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
