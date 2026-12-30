import FillCore
import SwiftUI

extension Modifier {
    var chipTitle: String {
        switch self {
        case .workout: "Workout +1"
        case .heat: "Hot / sweat +½"
        case .alcoholLastNight: "Alcohol last night +¾"
        case .drinkingToday: "Drinking today +½"
        case .electrolytes: "Electrolytes"
        }
    }

    var shortTitle: String {
        switch self {
        case .workout: "Workout"
        case .heat: "Hot / sweat"
        case .alcoholLastNight: "Alcohol last night"
        case .drinkingToday: "Drinking today"
        case .electrolytes: "Electrolytes"
        }
    }

    func isOn(in modifiers: DayModifiers) -> Bool {
        switch self {
        case .workout: modifiers.workout
        case .heat: modifiers.heat
        case .alcoholLastNight: modifiers.alcoholLastNight
        case .drinkingToday: modifiers.drinkingToday
        case .electrolytes: modifiers.electrolytes
        }
    }
}

struct CheckInCard: View {
    let model: AppModel
    let today: TodaySnapshot
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) var typeSize
    @ScaledMetric var chipWidth: CGFloat = 140

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            title
            if today.showsAlcoholCarryOver {
                carryOver
            }
            chips
            if today.showsElectrolyteTip {
                Label {
                    Text("Tip: consider adding electrolytes today instead of plain water alone.")
                } icon: {
                    Image(systemName: "lightbulb.fill").foregroundStyle(.orange)
                }
                .font(.footnote)
            }
        }
        .card()
    }

    private var title: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.tiny) {
                Text("Start-of-day check-in")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("Anything changing today's \(Format.number(today.target.bottles)) btl goal?")
                    .font(.subheadline)
                    .foregroundStyle(Style.secondaryText)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .frame(minWidth: Style.target, minHeight: Style.target)
            }
            .accessibilityLabel("Close check-in")
            .accessibilityIdentifier("today.checkIn.close")
        }
    }

    private var carryOver: some View {
        AdaptiveStack {
            Text("Alcohol from yesterday auto-added (+¾ btl)")
                .font(.footnote)
                .accessibilityIdentifier("today.carryOver")
            Button {
                model.setModifier(.alcoholLastNight, on: false)
            } label: {
                Text("Remove").frame(minWidth: Style.target, minHeight: Style.target)
            }
            .accessibilityLabel("Remove yesterday's alcohol")
            .accessibilityIdentifier("today.carryOver.remove")
        }
    }

    private var chips: some View {
        let column = typeSize.isAccessibilitySize
            ? GridItem(.flexible())
            : GridItem(.adaptive(minimum: chipWidth), spacing: Spacing.small)
        let shown = Modifier.allCases.filter { !(today.showsAlcoholCarryOver && $0 == .alcoholLastNight) }
        return LazyVGrid(columns: [column], spacing: Spacing.small) {
            ForEach(shown, id: \.self) { modifier in
                chip(modifier)
            }
        }
    }

    private func chip(_ modifier: Modifier) -> some View {
        let isOn = modifier.isOn(in: today.modifiers)
        return Button {
            model.setModifier(modifier, on: !isOn)
        } label: {
            HStack(spacing: Spacing.tiny) {
                if isOn {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(modifier.chipTitle).multilineTextAlignment(.center)
            }
            .font(.subheadline)
            .padding(.horizontal, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: Style.target)
            .background(
                isOn ? Color.accentColor.opacity(0.25) : Style.field,
                in: RoundedRectangle(cornerRadius: Style.radius)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("today.chip.\(modifier)")
    }
}

struct CheckInPill: View {
    let today: TodaySnapshot
    let onEdit: () -> Void

    var body: some View {
        AdaptiveStack {
            Text("Target \(Format.number(today.target.bottles)) btl · \(summary)")
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onEdit) {
                Text("Edit").frame(minWidth: Style.target, minHeight: Style.target)
            }
            .accessibilityLabel("Edit check-in")
            .accessibilityIdentifier("today.checkIn.edit")
        }
        .padding(.horizontal, Spacing.large)
        .padding(.vertical, Spacing.tiny)
        .background(Style.card, in: RoundedRectangle(cornerRadius: Style.radius))
    }

    private var summary: String {
        let active = Modifier.allCases.filter { $0.isOn(in: today.modifiers) }
        return active.isEmpty ? "Normal day" : active.map(\.shortTitle).joined(separator: ", ")
    }
}
