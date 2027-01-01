import FillCore
import SwiftUI

struct TargetSection: View {
    @Binding var draft: ProfileDraft
    let today: TodaySnapshot?
    let error: String?

    var body: some View {
        // The stepper edits the baseline, so today's chips are left out of it.
        let baseline = target(DayModifiers())
        let maxBottles = (200 / draft.bottleOz * 2).rounded(.down) / 2
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("Daily target").font(.headline).accessibilityAddTraits(.isHeader)
            Stepper(
                label: {
                    Text(Self.summary(baseline, metric: draft.usesMetric))
                        .monospacedDigit()
                        .accessibilityLabel(Self.summary(baseline, metric: draft.usesMetric, spoken: draft.usesMetric))
                },
                onIncrement: baseline.bottles < maxBottles
                    ? { setBottles(min(baseline.bottles + 0.5, maxBottles)) } : nil,
                onDecrement: baseline.bottles > 2
                    ? { setBottles(max(min(baseline.bottles - 0.5, maxBottles), 2)) } : nil
            )
            .frame(minHeight: Style.target)
            .accessibilityIdentifier("profile.target")
            Text(draft.manualTargetOverrideOz == nil ? "Calculated from your profile" : "Set by you")
                .font(.footnote)
                .foregroundStyle(Style.secondaryText)
            FieldError(message: error)
            if draft.manualTargetOverrideOz != nil {
                Button {
                    draft.manualTargetOverrideOz = nil
                } label: {
                    Text("Use calculated").frame(minHeight: Style.target)
                }
                .accessibilityIdentifier("profile.useCalculated")
            }
            let withChips = target(today?.modifiers ?? DayModifiers())
            if withChips.oz > 200 {
                Label {
                    Text("""
                    Today's target of \(Format.amount(withChips.oz, metric: draft.usesMetric)) is high. \
                    Drinking too much water can be harmful. Check with a doctor.
                    """)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("profile.caution")
            }
        }
        .card()
    }

    private static func summary(_ target: Target, metric: Bool, spoken: Bool = false) -> String {
        "\(Format.number(target.bottles)) btl (\(Format.amount(target.oz, metric: metric, spoken: spoken)))"
    }

    private func setBottles(_ bottles: Double) {
        draft.manualTargetOverrideOz = bottles * draft.bottleOz
    }

    private func target(_ modifiers: DayModifiers) -> Target {
        let dayKey = today?.window.dayKey ?? DayKey(rawValue: "")
        let profile = Profile(
            weightLbs: draft.weightLbs,
            bottleOz: draft.bottleOz,
            age: draft.age,
            manualTargetOverrideOz: draft.manualTargetOverrideOz,
            schedule: Schedule(
                wakeMinutes: draft.wakeMinutes,
                sleepMinutes: draft.sleepMinutes,
                cutoffBufferMinutes: draft.cutoffBufferMinutes
            ),
            isOnCreatine: draft.isOnCreatine,
            creatineLoadingDays: draft.isCreatineLoading ? dayKey...dayKey : nil,
            isHighProtein: draft.isHighProtein
        )
        return HydrationEngine.target(profile: profile, modifiers: modifiers, dayKey: dayKey)
    }
}
