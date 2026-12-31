import FillCore
import SwiftUI

struct BottleGrid: View {
    @Environment(\.dynamicTypeSize) var typeSize
    let target: Target
    let logged: Double
    let metric: Bool
    let onTap: (Int) -> Void

    private var count: Int { Int(target.bottles.rounded(.up)) }

    var body: some View {
        let columnCount = typeSize.isAccessibilitySize ? 3 : min(max(count, 4), 6)
        let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.small), count: columnCount)
        VStack(alignment: .leading, spacing: Spacing.small) {
            AdaptiveStack {
                Text("Tap a bottle to log or undo")
                if !typeSize.isAccessibilitySize {
                    Spacer()
                }
                Text("\(Format.amount(target.bottleOz, metric: metric)) each")
                    .accessibilityLabel("\(Format.amount(target.bottleOz, metric: metric, spoken: metric)) each")
            }
            .font(.footnote)
            .foregroundStyle(Style.secondaryText)
            LazyVGrid(columns: columns, spacing: Spacing.small) {
                ForEach(Array(1...max(count, 1)), id: \.self) { index in
                    BottleSlot(index: index, target: target, logged: logged) { onTap(index) }
                }
            }
        }
    }
}

private struct BottleSlot: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let index: Int
    let target: Target
    let logged: Double
    let action: () -> Void

    private let tolerance = 0.01
    private var isHalf: Bool { Double(index) > target.bottles }
    private var capacity: Double { isHalf ? 0.5 : 1 }
    private var fill: Double { min(max((logged - Double(index - 1)) / capacity, 0), 1) }
    private var isFull: Bool { logged >= min(Double(index), target.bottles) - tolerance }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Style.radius)
        Button(action: action) {
            ZStack {
                shape.fill(Style.card)
                Rectangle()
                    .fill(Color.accentColor.opacity(0.4))
                    .scaleEffect(x: 1, y: fill, anchor: .bottom)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: fill)
                mark
            }
            .frame(minWidth: Style.target, minHeight: 64)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(
                    isFull ? Color.accentColor : Color.secondary,
                    style: StrokeStyle(lineWidth: isFull ? 2 : 1, dash: isHalf ? [4, 3] : [])
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
        .accessibilityIdentifier("today.slot.\(index)")
    }

    @ViewBuilder private var mark: some View {
        if isFull {
            Image(systemName: "checkmark").font(.headline)
        } else {
            Text(isHalf ? "½" : "\(index)").font(.headline)
        }
    }

    private var label: String {
        let state: String
        if isFull {
            state = "full"
        } else if fill > tolerance {
            state = "partly full"
        } else {
            state = "empty"
        }
        let size = isHalf ? ", half size" : ""
        return "Bottle \(index) of \(Format.number(target.bottles))\(size), \(state)"
    }

    /// Mirrors HydrationEngine.edits(tappingSlot:logs:target:).
    private var hint: String {
        let value = min(Double(index), target.bottles)
        let isLastFilled = abs(value - logged) <= tolerance
        let goal = isLastFilled ? min(Double(index - 1), target.bottles) : value
        return "Sets today's total to \(Format.number(goal)) bottles"
    }
}
