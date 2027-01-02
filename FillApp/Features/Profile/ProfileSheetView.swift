import SwiftUI

struct ProfileSheetView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProfileDraft
    @State private var saveError: String?

    init(model: AppModel) {
        self.model = model
        _draft = State(initialValue: model.profile)
    }

    var body: some View {
        let errors = fieldErrors(draft)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    FieldError(message: saveError)
                    ProfileFields(draft: $draft, errors: errors)
                    SupplementToggles(draft: $draft)
                    cutoff(error: errors["cutoff"])
                    intensity
                    if model.alarms.isSupported {
                        AlarmSection(alarms: model.alarms, notificationsOff: model.notifications != .allowed)
                    }
                    // A half-typed bottle size has no target.
                    if errors["bottle"] == nil {
                        TargetSection(draft: $draft, today: model.today, error: errors["target"])
                    }
                    HealthSection(health: model.health)
                    CalculationInfo(metric: draft.usesMetric)
                }
                .padding(Spacing.large)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Style.screen)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("profile.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if model.save(draft) {
                            dismiss()
                        } else {
                            // Shown here because the app-level alert cannot appear over this sheet.
                            saveError = model.errorMessage
                            model.errorMessage = nil
                        }
                    }
                    .disabled(!errors.isEmpty)
                    .accessibilityIdentifier("profile.done")
                }
            }
        }
    }

    private func cutoff(error: String?) -> some View {
        let minutes = Binding<Double>(
            get: { Double(draft.cutoffBufferMinutes) },
            set: { draft.cutoffBufferMinutes = Int($0) }
        )
        return VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Quiet cutoff before sleep: \(draft.cutoffBufferMinutes) min")
            Slider(value: minutes, in: 30...180, step: 15)
                .frame(minHeight: Style.target)
                .accessibilityLabel("Quiet cutoff before sleep")
                .accessibilityValue("\(draft.cutoffBufferMinutes) minutes")
            Text("Stops reminders before bedtime so you aren't chugging water right before sleep.")
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
            FieldError(message: error)
        }
        .card()
    }

    private var intensity: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Nudge intensity")
            // A segmented control ignores Dynamic Type.
            AdaptiveStack {
                ForEach(NudgeIntensity.allCases, id: \.self) { choice in
                    let title = choice == .gentle ? "Gentle" : "Firm"
                    ChoiceButton(title: title, isSelected: draft.intensity == choice) {
                        draft.intensity = choice
                    }
                    .accessibilityLabel("\(title) nudges")
                    .accessibilityIdentifier("profile.intensity.\(title.lowercased())")
                }
            }
        }
        .card()
    }
}
