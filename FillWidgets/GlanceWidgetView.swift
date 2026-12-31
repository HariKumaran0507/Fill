import SwiftUI
import WidgetKit

/// Lock Screen widgets. A tap opens the app.
struct GlanceWidgetView: View {
    let state: WidgetState?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let state {
            content(state)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(state.spoken)
        } else {
            Text(StoreContainer.isShared ? "Open Fill" : "Not available in this install")
                .font(.headline)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
        }
    }

    @ViewBuilder private func content(_ state: WidgetState) -> some View {
        if family == .accessoryCircular {
            Gauge(value: state.fraction) {
                Text("Bottles")
            } currentValueLabel: {
                VStack(spacing: 0) {
                    Image(systemName: state.status.symbol)
                        .font(.caption2)
                    Text(Format.number(state.loggedBottles))
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.count)
                    .font(.headline)
                    .widgetAccentable()
                Label(state.status.word, systemImage: state.status.symbol)
                    .font(.caption)
                ProgressView(value: state.fraction)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }
}
