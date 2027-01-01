import SwiftUI

struct SetupView: View {
    let model: AppModel
    @State private var draft: ProfileDraft
    @State private var isExplaining = false
    @State private var isFinishing = false

    init(model: AppModel) {
        self.model = model
        _draft = State(initialValue: model.profile)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    if isExplaining {
                        nudgeStep
                    } else {
                        profileStep
                    }
                }
                .padding(Spacing.large)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Style.screen)
        .statusBarBackdrop()
            .navigationTitle(isExplaining ? "Nudges" : "Set up Fill")
        }
    }

    @ViewBuilder private var profileStep: some View {
        let errors = fieldErrors(draft)
        ProfileFields(draft: $draft, errors: errors, metricID: "setup.metric")
        SupplementToggles(draft: $draft)
        ForEach(["cutoff", "target"], id: \.self) { field in
            FieldError(message: errors[field])
        }
        Button {
            isExplaining = true
        } label: {
            ProminentLabel(title: "Continue")
        }
        .buttonStyle(.borderedProminent)
        .disabled(!errors.isEmpty)
        .accessibilityIdentifier("setup.continue")
    }

    @ViewBuilder private var nudgeStep: some View {
        Image(systemName: "bell.badge")
            .font(.largeTitle)
            .foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
        Text("Fill sends a reminder only when you fall behind your pace for the day.")
            .font(.title3)
        Button {
            isFinishing = true
            Task {
                // Ask first: saving completes setup and replaces this screen.
                _ = await model.requestNotifications()
                finish()
            }
        } label: {
            ProminentLabel(title: "Turn on nudges")
        }
        .buttonStyle(.borderedProminent)
        .disabled(isFinishing)
        .accessibilityIdentifier("setup.enableNudges")
        Button {
            finish()
        } label: {
            Text("Not now").frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.bordered)
        .disabled(isFinishing)
        .accessibilityIdentifier("setup.skipNudges")
    }

    private func finish() {
        if !model.save(draft) {
            isFinishing = false
        }
    }
}
