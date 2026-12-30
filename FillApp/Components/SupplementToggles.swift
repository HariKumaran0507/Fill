import SwiftUI

struct SupplementToggles: View {
    @Binding var draft: ProfileDraft

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            Text("Baseline supplements & diet")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            row(
                "Creatine maintenance (+12 oz)",
                detail: "Steady 3–5 g daily dose. Modest buffer since creatine draws water into muscle cells.",
                isOn: $draft.isOnCreatine
            )
            row(
                "Creatine loading (+24 oz)",
                detail: "Only for the first 5–7 days after starting creatine (~20 g/day). "
                    + "Skip for normal daily use; auto-reverts after 7 days.",
                isOn: $draft.isCreatineLoading
            )
            row(
                "High-protein diet (+8 oz)",
                detail: "Adds a small buffer if you consistently eat ~1 g protein per lb of body weight.",
                isOn: $draft.isHighProtein
            )
        }
        .card()
    }

    private func row(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                Text(title)
                Text(detail).font(.footnote).foregroundStyle(Style.secondaryText)
            }
        }
        .frame(minHeight: Style.target)
    }
}
