import SwiftUI

/// Preset bottle sizes, or one typed in the chosen units.
struct BottlePicker: View {
    private static let presets: [Double] = [16, 24, 32, 40]

    @Binding private var draft: ProfileDraft
    private let error: String?
    private let isTyping: FocusState<Bool>.Binding
    @State private var isCustom: Bool
    @State private var text: String

    init(draft: Binding<ProfileDraft>, error: String?, isTyping: FocusState<Bool>.Binding) {
        _draft = draft
        self.error = error
        self.isTyping = isTyping
        let current = draft.wrappedValue
        _isCustom = State(initialValue: !Self.presets.contains(current.bottleOz))
        _text = State(initialValue: Format.volumeField(current.bottleOz, metric: current.usesMetric))
    }

    var body: some View {
        let unit = Format.unit(metric: draft.usesMetric)
        VStack(alignment: .leading, spacing: Spacing.tiny) {
            Text("Bottle size (\(unit))").font(.subheadline)
            AdaptiveStack {
                ForEach(Self.presets, id: \.self) { size in
                    presetButton(size)
                }
            }
            choice("Custom", isSelected: isCustom) {
                text = Format.volumeField(draft.bottleOz, metric: draft.usesMetric)
                isCustom = true
            }
            .accessibilityLabel("Custom bottle size")
            .accessibilityIdentifier("profile.bottle.custom")
            if isCustom {
                customField(unit: unit)
            }
            FieldError(message: error)
        }
        .onChange(of: text) { _, newText in
            draft.bottleOz = Format.storedOunces(newText, keeping: draft.bottleOz, metric: draft.usesMetric)
        }
        .onChange(of: draft.usesMetric) { _, metric in
            text = Format.volumeField(draft.bottleOz, metric: metric)
        }
    }

    private func customField(unit: String) -> some View {
        NumberField(
            title: "Custom size (\(unit))",
            text: $text,
            keyboard: draft.usesMetric ? .numberPad : .decimalPad,
            identifier: "profile.bottle.field",
            isTyping: isTyping,
            spokenTitle: "Custom size in \(Format.unit(metric: draft.usesMetric, spoken: true))"
        )
    }

    private func presetButton(_ size: Double) -> some View {
        let metric = draft.usesMetric
        return choice(Format.volume(size, metric: metric), isSelected: !isCustom && draft.bottleOz == size) {
            draft.bottleOz = size
            isCustom = false
        }
        .accessibilityLabel("\(Format.amount(size, metric: metric, spoken: true)) bottle")
        .accessibilityIdentifier("profile.bottle.\(Int(size))")
    }

    private func choice(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.tiny) {
                if isSelected {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(title)
            }
            .frame(maxWidth: .infinity, minHeight: Style.target)
            .background(
                isSelected ? Color.accentColor.opacity(0.25) : Style.field,
                in: RoundedRectangle(cornerRadius: Style.radius)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
