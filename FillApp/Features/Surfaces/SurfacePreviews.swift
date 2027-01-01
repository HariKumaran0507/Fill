import SwiftUI

/// Drawn examples of what Fill shows outside the app. Nothing in them can be tapped.
struct SurfacePreview: View {
    let surface: Surface

    var body: some View {
        switch surface.id {
        case "widgets": example { widget }
        case "liveActivity": example { liveActivity }
        default:
            Image(systemName: surface.symbol)
                .font(.largeTitle)
                .foregroundStyle(Style.secondaryText)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    private func example(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Example")
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.medium)
        .background(Style.screen, in: RoundedRectangle(cornerRadius: Style.radius))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("surfaces.\(surface.id).preview")
    }

    private var widget: some View {
        AdaptiveStack(spacing: Spacing.medium) {
            Circle()
                .trim(from: 0, to: 2 / 4.5)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .background(Circle().stroke(Style.button, lineWidth: 6))
                .frame(width: 40, height: 40)
                .padding(3)
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                Text("2 / 4.5 btl").font(.headline)
                Text("On pace")
                    .font(.footnote)
                    .foregroundStyle(Style.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            PreviewButton(title: "+1 Btl", isProminent: true)
        }
    }

    private var liveActivity: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            AdaptiveStack {
                Label("Fill", systemImage: "drop.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("2 / 4.5 btl")
            }
            .font(.headline)
            bar("Pace", value: 0.5)
            bar("Bottles", value: 2 / 4.5)
            AdaptiveStack {
                PreviewButton(title: "+½", isProminent: false)
                PreviewButton(title: "+1", isProminent: true)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func bar(_ title: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
            ProgressView(value: value).accessibilityHidden(true)
        }
    }
}

private struct PreviewButton: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    let isProminent: Bool

    var body: some View {
        let onAccent = colorScheme == .dark ? Color.black : Color.white
        Text(title)
            .font(.subheadline.bold())
            .foregroundStyle(isProminent ? onAccent : Color.primary)
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .background(isProminent ? Color.accentColor : Style.button, in: Capsule())
    }
}
