import SwiftUI

/// Error text by field name, for showing beside each input.
@MainActor
func fieldErrors(_ draft: ProfileDraft) -> [String: String] {
    var result: [String: String] = [:]
    for case let .invalid(field, reason) in HydrationStore.validate(draft) {
        result[field] = reason
    }
    return result
}

/// Weight, age, bottle size, wake and sleep, shared by setup and Profile.
struct ProfileFields: View {
    @Binding private var draft: ProfileDraft
    private let errors: [String: String]
    @State private var weightText: String
    @State private var ageText: String
    @FocusState private var isTyping: Bool

    init(draft: Binding<ProfileDraft>, errors: [String: String]) {
        _draft = draft
        self.errors = errors
        _weightText = State(initialValue: Format.number(draft.wrappedValue.weightLbs))
        _ageText = State(initialValue: String(draft.wrappedValue.age))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            numberField("Weight (lb)", text: $weightText, keyboard: .decimalPad, field: "weight")
            numberField("Age", text: $ageText, keyboard: .numberPad, field: "age")
            bottlePicker
            timePicker("Wake time", minutes: $draft.wakeMinutes)
            timePicker("Sleep time", minutes: $draft.sleepMinutes)
            FieldError(message: errors["sleep"])
        }
        .card()
        .onChange(of: weightText) { _, text in
            // Unreadable input becomes 0 so validation rejects it instead of keeping the old value.
            let value = Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
            draft.weightLbs = value.isFinite ? value : 0
        }
        .onChange(of: ageText) { _, text in
            draft.age = Int(text) ?? 0
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isTyping = false }
            }
        }
    }

    private func numberField(
        _ title: String,
        text: Binding<String>,
        keyboard: UIKeyboardType,
        field: String
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text(title).font(.subheadline).accessibilityHidden(true)
            TextField(title, text: text)
                .keyboardType(keyboard)
                .focused($isTyping)
                .padding(.horizontal, Spacing.medium)
                .frame(minHeight: Style.target)
                .background(Style.field, in: RoundedRectangle(cornerRadius: Style.radius))
                .accessibilityLabel(title)
                .accessibilityIdentifier("profile.\(field)")
            FieldError(message: errors[field])
        }
    }

    private var bottlePicker: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text("Bottle size (oz)").font(.subheadline)
            AdaptiveStack {
                ForEach([16, 24, 32, 40], id: \.self) { size in
                    bottleButton(size)
                }
            }
            FieldError(message: errors["bottle"])
        }
    }

    private func bottleButton(_ size: Int) -> some View {
        let isSelected = draft.bottleOz == Double(size)
        return Button {
            draft.bottleOz = Double(size)
        } label: {
            HStack(spacing: Spacing.tiny) {
                if isSelected {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text("\(size)")
            }
            .frame(maxWidth: .infinity, minHeight: Style.target)
            .background(
                isSelected ? Color.accentColor.opacity(0.25) : Style.field,
                in: RoundedRectangle(cornerRadius: Style.radius)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(size) ounce bottle")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("profile.bottle.\(size)")
    }

    private func timePicker(_ title: String, minutes: Binding<Int>) -> some View {
        // Minutes are shown as a GMT time on a fixed day, so daylight saving cannot shift them.
        let date = Binding<Date>(
            get: { Date(timeIntervalSinceReferenceDate: Double(minutes.wrappedValue) * 60) },
            set: { value in
                let total = Int((value.timeIntervalSinceReferenceDate / 60).rounded())
                minutes.wrappedValue = ((total % 1440) + 1440) % 1440
            }
        )
        return DatePicker(title, selection: date, displayedComponents: .hourAndMinute)
            .environment(\.timeZone, .gmt)
            .frame(minHeight: Style.target)
    }
}
