import AppIntents
import SwiftUI
import WidgetKit

struct HomeWidgetView: View {
    let state: WidgetState?
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let state {
            content(state)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        } else {
            Text("Open Fill")
                .font(.headline)
        }
    }

    @ViewBuilder private func content(_ state: WidgetState) -> some View {
        if family == .systemMedium {
            HStack(spacing: 12) {
                ring(state, size: 64)
                summary(state)
                Spacer(minLength: 0)
                logButton
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ring(state, size: 44)
                    Spacer(minLength: 0)
                    Image(systemName: state.status.symbol)
                        .foregroundStyle(state.status.tint)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(state.count)
                        .font(.headline)
                    Text(state.status.word)
                        .font(.caption)
                        .foregroundStyle(Color.primary.opacity(0.7))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(state.spoken)
                logButton
            }
        }
    }

    private func summary(_ state: WidgetState) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.count)
                .font(.headline)
            Label {
                Text(state.status.word)
                    .foregroundStyle(Color.primary.opacity(0.7))
            } icon: {
                Image(systemName: state.status.symbol)
                    .foregroundStyle(state.status.tint)
            }
            .font(.caption)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.spoken)
    }

    /// The count beside it says the same to VoiceOver.
    private func ring(_ state: WidgetState, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.15), lineWidth: 6)
            Circle()
                .trim(from: 0, to: state.fraction)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            Text(state.fraction, format: .percent.precision(.fractionLength(0)))
                .font(.caption2.bold())
                .padding(6)
        }
        .padding(3)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// A prominent button's label can vanish into its fill in tinted mode.
    @ViewBuilder private var logButton: some View {
        let button = Button(intent: LogBottleIntent(amount: .full, source: .widget)) {
            Text("+1 Btl")
                .font(.subheadline.bold())
                .frame(maxWidth: family == .systemSmall ? .infinity : nil, minHeight: 30)
        }
        .accessibilityLabel("Log one bottle")
        if renderingMode == .fullColor {
            // The dark mode accent is too light for white text.
            button.buttonStyle(.borderedProminent)
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
        } else {
            button.buttonStyle(.bordered)
        }
    }
}
