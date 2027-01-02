import SwiftUI

/// Takes effect at once, not with Done.
struct AlarmSection: View {
    let alarms: AlarmScheduler
    let notificationsOff: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Alarm")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Toggle("Alarm if I miss a nudge", isOn: isOn)
                .frame(minHeight: Style.target)
                .disabled(alarms.isRequesting)
                .accessibilityIdentifier("profile.alarm")
            Text("""
                If you don't log after a nudge, the next one vibrates until you stop it, even on silent or in a \
                Focus. It never goes off after your quiet cutoff or while muted.
                """)
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
            FieldError(message: message)
        }
        .card()
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { alarms.isEnabled || alarms.isRequesting },
            set: { value in Task { await alarms.setEnabled(value) } }
        )
    }

    private var message: String? {
        if alarms.isEnabled && notificationsOff { return "Nudges are off, so the alarm can't go off." }
        return switch alarms.state {
        case .off, .active: nil
        case .denied: "Turn on Alarms for Fill in Settings. Until then you get a normal nudge."
        case .failed(let code): "Couldn't set the alarm (\(code)). You get a normal nudge instead."
        }
    }
}
