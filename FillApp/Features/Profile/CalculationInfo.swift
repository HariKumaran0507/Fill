import SwiftUI

struct CalculationInfo: View {
    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Baseline: your weight in lb x 0.53 = oz of drinks a day. It is based on the NASEM total water "
                    + "intake, less about 20% that comes from food.")
                Text("Supplements add: creatine +12 oz, loading +24 oz, high protein +8 oz.")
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
            Text("How this is calculated").frame(minHeight: Style.target)
        }
        .card()
    }
}
