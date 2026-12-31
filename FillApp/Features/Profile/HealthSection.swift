import SwiftUI

/// Takes effect at once, not with Done.
struct HealthSection: View {
    let health: HealthMirror

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Apple Health")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Toggle("Save to Apple Health", isOn: isOn)
                .frame(minHeight: Style.target)
                .disabled(health.isRequesting || (health.state == .unavailable && !health.isEnabled))
                .accessibilityIdentifier("profile.health")
            Text("Saves the water you log to Apple Health. Fill never counts water from other apps.")
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
                .accessibilityIdentifier("profile.health.description")
            FieldError(message: message)
        }
        .card()
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { health.isEnabled || health.isRequesting },
            set: { value in Task { await health.setEnabled(value) } }
        )
    }

    private var message: String? {
        switch health.state {
        case .off, .active: nil
        case .denied: "Turn on Water for Fill in the Health app"
        case .unavailable: "Not available in this install"
        case .failed: "Couldn't save to Apple Health. Fill will try again after your next change."
        }
    }
}
