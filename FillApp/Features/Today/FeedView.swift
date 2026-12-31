import SwiftUI

struct FeedView: View {
    let drinks: [LoggedDrink]
    let metric: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Logged today")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if drinks.isEmpty {
                Text("No bottles logged yet. Tap +1 Bottle to start.")
                    .font(.subheadline)
                    .foregroundStyle(Style.secondaryText)
                    .accessibilityIdentifier("today.feed.empty")
            } else {
                ForEach(drinks) { drink in
                    row(drink)
                    if drink.id != drinks.last?.id {
                        Divider()
                    }
                }
            }
        }
        .card()
    }

    private func row(_ drink: LoggedDrink) -> some View {
        AdaptiveStack {
            Text(Format.drink(bottles: drink.bottles, ounces: drink.ounces, metric: metric))
                .accessibilityLabel(
                    Format.drink(bottles: drink.bottles, ounces: drink.ounces, metric: metric, spoken: metric)
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(Format.source(drink.source)) · \(Format.time(drink.timestamp))")
                .foregroundStyle(Style.secondaryText)
        }
        .font(.subheadline)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}
