import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

private typealias ActivityState = FillActivityAttributes.ContentState

struct FillLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FillActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Fill", systemImage: "drop.fill")
                        .font(.subheadline.bold())
                    Spacer()
                    CountText(state: context.state)
                }
                ActivityBody(state: context.state, isStale: context.isStale)
            }
            .padding(12)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .widgetURL(URL(string: "fill://today"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Fill", systemImage: "drop.fill")
                        .font(.subheadline.bold())
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountText(state: context.state)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ActivityBody(state: context.state, isStale: context.isStale)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
            } compactLeading: {
                StatusSymbol(state: context.state, isStale: context.isStale)
            } compactTrailing: {
                Text("\(Format.number(context.state.loggedBottles))/\(Format.number(context.state.targetBottles))")
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel(context.state.spoken)
            } minimal: {
                VStack(spacing: 0) {
                    StatusSymbol(state: context.state, isStale: context.isStale)
                    Text(Format.number(context.state.loggedBottles))
                        .monospacedDigit()
                }
                .font(.caption2)
                .minimumScaleFactor(0.6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(context.state.spoken)
            }
            .widgetURL(URL(string: "fill://today"))
        }
    }
}

extension ActivityState {
    fileprivate var spoken: String {
        "\(Format.number(loggedBottles)) of \(Format.number(targetBottles)) bottles"
    }
}

private struct StatusSymbol: View {
    let state: ActivityState
    let isStale: Bool

    var body: some View {
        if state.isGoalMet {
            Image(systemName: "checkmark.seal.fill")
                .accessibilityLabel("Goal reached")
        } else if isStale {
            Image(systemName: "moon.fill")
                .accessibilityLabel("Quiet window")
        } else {
            Image(systemName: "drop.fill")
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel("Fill")
        }
    }
}

private struct CountText: View {
    let state: ActivityState

    var body: some View {
        Text("\(Format.number(state.loggedBottles)) / \(Format.number(state.targetBottles)) btl")
            .font(.headline)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityLabel(state.spoken)
    }
}

/// Everything under the title, kept short: the Lock Screen cuts off above 160 points.
private struct ActivityBody: View {
    let state: ActivityState
    let isStale: Bool

    var body: some View {
        if state.isGoalMet {
            Label("Goal reached!", systemImage: "checkmark.seal.fill")
                .font(.subheadline.bold())
        } else if isStale {
            // The app is not running at the cutoff, so the system marks the activity stale instead.
            Label("Quiet window", systemImage: "moon.fill")
                .font(.subheadline.bold())
        } else {
            VStack(spacing: 6) {
                bar("Pace") {
                    ProgressView(timerInterval: state.wake...state.cutoff, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .accessibilityLabel("Pace, from wake to cutoff")
                }
                bar("Bottles") {
                    ProgressView(value: min(max(state.loggedBottles / state.targetBottles, 0), 1))
                        .accessibilityLabel("Bottles logged")
                        .accessibilityValue(state.spoken)
                }
                controls
            }
        }
    }

    private func bar(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.primary.opacity(0.7))
                .frame(width: 52, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityHidden(true)
            content()
                .tint(Color.accentColor)
        }
    }

    /// The log buttons never give way to Undo, so a lingering Undo blocks nothing.
    private var controls: some View {
        HStack(spacing: 8) {
            if let last = state.lastLog {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Logged \(last.label)")
                        .font(.caption.bold())
                    ProgressView(
                        timerInterval: last.undoUntil.addingTimeInterval(-ActivityState.undoWindow)...last.undoUntil,
                        countsDown: true
                    ) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .accessibilityHidden(true)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: 90)
                Button(intent: UndoLogIntent(logID: last.id)) {
                    buttonText("Undo")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Undo \(last.label) bottles")
            }
            Spacer(minLength: 0)
            Button(intent: LogBottleIntent(amount: .half, source: .liveActivity)) {
                buttonText("+½")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Log half a bottle")
            Button(intent: LogBottleIntent(amount: .full, source: .liveActivity)) {
                buttonText("+1", color: .white)
            }
            .buttonStyle(.borderedProminent)
            // Darker than the accent's dark variant, which is too light behind white text.
            .tint(Color(red: 0, green: 0.333, blue: 0.667))
            .accessibilityLabel("Log one bottle")
        }
    }

    private func buttonText(_ title: String, color: Color = .primary) -> some View {
        Text(title)
            .font(.subheadline.bold())
            .foregroundStyle(color)
            .lineLimit(1)
            .frame(minWidth: 28, minHeight: 30)
    }
}
