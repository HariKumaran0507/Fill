import SwiftUI

struct LogControls: View {
    let bottleOz: Double
    let canUndo: Bool
    let onLog: (LogAmount) -> Void
    let onUndo: () -> Void
    let onCustom: () -> Void

    var body: some View {
        VStack(spacing: Spacing.small) {
            Button {
                onLog(.full)
            } label: {
                ProminentLabel(title: "+1 Bottle (\(Format.ounces(bottleOz)) oz)").font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("today.addFull")
            AdaptiveStack {
                Button {
                    onLog(.half)
                } label: {
                    label("+½ Bottle (\(Format.ounces(bottleOz / 2)) oz)")
                }
                .accessibilityIdentifier("today.addHalf")
                Button(action: onUndo) {
                    label("Undo Last")
                }
                .disabled(!canUndo)
                .accessibilityIdentifier("today.undo")
            }
            Button(action: onCustom) {
                label("+ Custom oz")
            }
            .accessibilityIdentifier("today.custom")
        }
        .buttonStyle(.bordered)
    }

    private func label(_ title: String) -> some View {
        BorderedLabel(title: title)
    }
}

/// Accent text on the button's accent tint is too faint.
private struct BorderedLabel: View {
    @Environment(\.isEnabled) var isEnabled
    let title: String

    var body: some View {
        Text(title)
            .frame(maxWidth: .infinity, minHeight: 32)
            .foregroundStyle(isEnabled ? Color.primary : Style.secondaryText)
    }
}
