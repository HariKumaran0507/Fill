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

/// Units, weight, age, bottle size, wake and sleep, shared by setup and Profile.
struct ProfileFields: View {
    @Binding private var draft: ProfileDraft
    private let errors: [String: String]
    private let metricID: String
    @State private var weightText: String
    @State private var ageText: String
    @FocusState private var isTyping: Bool

    init(draft: Binding<ProfileDraft>, errors: [String: String], metricID: String = "profile.metric") {
        _draft = draft
        self.errors = errors
        self.metricID = metricID
        let current = draft.wrappedValue
        _weightText = State(initialValue: Format.weightField(current.weightLbs, metric: current.usesMetric))
        _ageText = State(initialValue: String(current.age))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            Toggle("Metric units (kg, mL)", isOn: $draft.usesMetric)
                .frame(minHeight: Style.target)
                .accessibilityLabel("Metric units, kilograms and milliliters")
                .accessibilityIdentifier(metricID)
            weightAndAge
            BottlePicker(draft: $draft, error: errors["bottle"], isTyping: $isTyping)
            timePicker("Wake time", minutes: $draft.wakeMinutes)
            timePicker("Sleep time", minutes: $draft.sleepMinutes)
            FieldError(message: errors["sleep"])
        }
        .card()
        .onChange(of: weightText) { _, text in
            draft.weightLbs = Format.storedPounds(text, keeping: draft.weightLbs, metric: draft.usesMetric)
        }
        .onChange(of: draft.usesMetric) { _, metric in
            weightText = Format.weightField(draft.weightLbs, metric: metric)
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

    @ViewBuilder private var weightAndAge: some View {
        NumberField(
            title: draft.usesMetric ? "Weight (kg)" : "Weight (lb)",
            text: $weightText,
            keyboard: .decimalPad,
            identifier: "profile.weight",
            isTyping: $isTyping,
            error: errors["weight"]
        )
        NumberField(
            title: "Age",
            text: $ageText,
            keyboard: .numberPad,
            identifier: "profile.age",
            isTyping: $isTyping,
            error: errors["age"]
        )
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
