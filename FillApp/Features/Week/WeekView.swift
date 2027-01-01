import FillCore
import SwiftUI

struct WeekView: View {
    let model: AppModel
    @Environment(\.dynamicTypeSize) var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                Text("This Week")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                if let week = model.week, hasData(week) {
                    content(week)
                } else {
                    Text("Your week starts today. Log a bottle to see it here.")
                        .card()
                        .accessibilityIdentifier("week.empty")
                }
            }
            .padding(Spacing.large)
        }
        .background(Style.screen)
        .statusBarBackdrop()
    }

    private func hasData(_ week: WeekSummary) -> Bool {
        week.days.contains { !$0.isToday || $0.bottles > 0 }
    }

    @ViewBuilder
    private func content(_ week: WeekSummary) -> some View {
        AdaptiveStack(spacing: Spacing.huge) {
            stat("7-day average", "\(Format.number(week.averageBottles)) btl", id: "week.average")
            stat("Goal hit rate", "\(week.hitCount) / \(week.days.count)", id: "week.hitRate")
        }
        .card()
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text("Last 7 days")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if typeSize.isAccessibilitySize {
                ForEach(week.days) { day in
                    WeekRow(day: day)
                }
            } else {
                WeekChart(days: week.days)
            }
        }
        .card()
        Text("Partial days still count. Finishing within half a bottle of your target counts as a hit.")
            .font(.footnote)
            .foregroundStyle(Style.secondaryText)
    }

    private func stat(_ title: String, _ value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Style.secondaryText)
            Text(value)
                .font(.title2.bold())
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
