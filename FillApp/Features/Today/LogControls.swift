import SwiftUI

struct LogControls: View {
    let bottleOz: Double
    let canUndo: Bool
    let metric: Bool
    let onLog: (LogAmount) -> Void
    let onUndo: () -> Void
    let onCustom: () -> Void

    var body: some View {
        VStack(spacing: Spacing.small) {
            Button {
                onLog(.full)
            } label: {
                ProminentLabel(title: "+1 Bottle (\(Format.amount(bottleOz, metric: metric)))").font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel("+1 Bottle (\(Format.amount(bottleOz, metric: metric, spoken: true)))")
            .accessibilityIdentifier("today.addFull")
            AdaptiveStack {
                Button {
                    onLog(.half)
                } label: {
                    label("+½ Bottle (\(Format.amount(bottleOz / 2, metric: metric)))")
                }
                .accessibilityLabel("+½ Bottle (\(Format.amount(bottleOz / 2, metric: metric, spoken: true)))")
                .accessibilityIdentifier("today.addHalf")
                Button(action: onUndo) {
                    label("Undo Last")
                }
                .disabled(!canUndo)
                .accessibilityIdentifier("today.undo")
            }
            Button(action: onCustom) {
                label("+ Custom \(Format.unit(metric: metric))")
            }
            .accessibilityLabel("+ Custom \(Format.unit(metric: metric, spoken: true))")
            .accessibilityIdentifier("today.custom")
        }
        .buttonStyle(.plain)
    }

    private func label(_ title: String) -> some View {
        BorderedLabel(title: title)
    }
}

/// The system bordered style is nearly invisible on the bar behind these buttons.
private struct BorderedLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .padding(.horizontal, Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: Style.target)
            .background(Style.button, in: Capsule())
            .contentShape(Capsule())
    }
}
