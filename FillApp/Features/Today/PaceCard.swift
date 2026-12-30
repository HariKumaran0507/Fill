import FillCore
import SwiftUI

struct PaceCard: View {
    @Environment(\.dynamicTypeSize) var typeSize
    let today: TodaySnapshot
    let notificationsOff: Bool

    private var copy: PaceCopy {
        PaceCopy(
            status: today.pace.status,
            delta: today.pace.deltaBottles,
            nextNudge: today.nextNudge,
            mutedUntil: today.mutedUntil,
            cutoff: today.window.cutoffStart,
            notificationsOff: notificationsOff
        )
    }

    private var dotColor: Color {
        switch today.pace.status {
        case .goalMet: .green
        case .behindPace: .orange
        case .onPace, .ahead: .accentColor
        case .quietWindow, .muted: .secondary
        }
    }

    var body: some View {
        let trailing: HorizontalAlignment = typeSize.isAccessibilitySize ? .leading : .trailing
        AdaptiveStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                HStack(spacing: Spacing.small) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)
                    Text(copy.title)
                        .font(.headline)
                        .accessibilityIdentifier("today.status")
                }
                Text(copy.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Style.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: trailing, spacing: Spacing.tiny) {
                Text("\(Format.number(today.pace.loggedBottles)) / \(Format.number(today.target.bottles))")
                    .font(.largeTitle.bold())
                    .accessibilityIdentifier("today.fraction")
                Text("\(Format.ounces(today.pace.loggedOz)) / \(Format.ounces(today.target.oz)) oz")
                    .font(.subheadline)
                    .foregroundStyle(Style.secondaryText)
                    .accessibilityIdentifier("today.ounces")
            }
            .monospacedDigit()
        }
        .card()
    }
}
