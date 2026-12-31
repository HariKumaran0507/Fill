import SwiftUI

struct SupplementToggles: View {
    @Binding var draft: ProfileDraft

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            Text("Baseline supplements & diet")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            row(
                "Creatine maintenance",
                ounces: 12,
                detail: "Steady 3–5 g daily dose. Modest buffer since creatine draws water into muscle cells.",
                isOn: $draft.isOnCreatine
            )
            row(
                "Creatine loading",
                ounces: 24,
                detail: "Only for the first 5–7 days after starting creatine (~20 g/day). "
                    + "Skip for normal daily use; auto-reverts after 7 days.",
                isOn: $draft.isCreatineLoading
            )
            row(
                "High-protein diet",
                ounces: 8,
                detail: "Adds a small buffer if you consistently eat \(protein) of body weight.",
                isOn: $draft.isHighProtein
            )
        }
        .card()
    }

    private var protein: String {
        draft.usesMetric ? "~2.2 g protein per kg" : "~1 g protein per lb"
    }

    private func row(_ name: String, ounces: Double, detail: String, isOn: Binding<Bool>) -> some View {
        let metric = draft.usesMetric
        return Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                Text("\(name) (+\(Format.amount(ounces, metric: metric)))")
                    .accessibilityLabel("\(name) (+\(Format.amount(ounces, metric: metric, spoken: metric)))")
                Text(detail).font(.footnote).foregroundStyle(Style.secondaryText)
            }
        }
        .frame(minHeight: Style.target)
    }
}
