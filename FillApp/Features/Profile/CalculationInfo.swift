import SwiftUI

struct CalculationInfo: View {
    let metric: Bool

    private var baseline: String {
        metric ? "your weight in kg x 34.6 = mL" : "your weight in lb x 0.53 = oz"
    }

    private var supplements: String {
        let creatine = Format.amount(12, metric: metric)
        let loading = Format.amount(24, metric: metric)
        let protein = Format.amount(8, metric: metric)
        return "creatine +\(creatine), loading +\(loading), high protein +\(protein)"
    }

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Baseline: \(baseline) of drinks a day. It is based on the NASEM total water "
                    + "intake, less about 20% that comes from food.")
                Text("Supplements add: \(supplements).")
                Text("Daily check-in adds: workout +1 bottle, hot / sweat +½, alcohol last night +¾, "
                    + "drinking today +½.")
                Text("A target you set yourself replaces the baseline and supplements. The result is rounded to "
                    + "half bottles, at least 2.")
                Text("Age does not change the number. These are estimates only and not medical advice.")
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.small)
        } label: {
            Text("How this is calculated")
                .frame(minHeight: Style.target)
                .accessibilityIdentifier("profile.calculation")
        }
        .card()
    }
}
