import Charts
import FillCore
import SwiftUI
import UIKit

struct WeekChart: View {
    let days: [WeekDay]

    var body: some View {
        // Headroom so the value and checkmark above the tallest bar are not clipped.
        let top = max(days.map(\.bottles).max() ?? 0, 1) * 1.35
        Chart(days) { day in
            BarMark(x: .value("Day", day.id), y: .value("Bottles", day.bottles), width: .fixed(28))
                .foregroundStyle(day.isHit ? Color.accentColor : Color(uiColor: .systemGray3))
                .annotation(position: .top, spacing: Spacing.tiny) {
                    VStack(spacing: Spacing.tiny) {
                        if day.isHit {
                            Image(systemName: "checkmark")
                        }
                        Text(Format.number(day.bottles))
                    }
                    .font(.footnote)
                    .accessibilityHidden(true)
                }
                .accessibilityLabel(WeekCopy.barLabel(day))
                .accessibilityIdentifier("week.day.\(day.id)")
        }
        .chartYScale(domain: 0...top)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let id = value.as(String.self), let day = days.first(where: { $0.id == id }) {
                        Text(WeekCopy.weekday(day.dayKey, isToday: day.isToday, short: true))
                            .foregroundStyle(Style.secondaryText)
                    }
                }
            }
        }
        .frame(height: 220)
    }
}

/// Replaces the chart at accessibility text sizes.
struct WeekRow: View {
    let day: WeekDay

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text(WeekCopy.weekday(day.dayKey, isToday: day.isToday, short: false))
                .font(.headline)
            Text(WeekCopy.bottles(day.bottles))
            Label(day.isHit ? "Goal hit" : "Goal not hit", systemImage: day.isHit ? "checkmark" : "minus")
                .foregroundStyle(Style.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeekCopy.barLabel(day))
        .accessibilityIdentifier("week.day.\(day.id)")
    }
}
