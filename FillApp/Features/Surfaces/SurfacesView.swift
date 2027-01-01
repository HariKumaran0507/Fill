import SwiftUI

struct SurfacesView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                Text("Shortcuts")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Set up faster ways to log.")
                    .foregroundStyle(Style.secondaryText)
                ForEach(Surface.all) { surface in
                    SurfaceCard(surface: surface, widgetFailure: model.widgetFailure)
                }
            }
            .padding(Spacing.large)
        }
        .background(Style.screen)
        .statusBarBackdrop()
    }
}

private struct SurfaceCard: View {
    let surface: Surface
    let widgetFailure: OSStatus?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(surface.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(surface.effort)
                .font(.subheadline)
                .foregroundStyle(Style.secondaryText)
            Image(systemName: surface.symbol)
                .font(.largeTitle)
                .foregroundStyle(Style.secondaryText)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            Text(surface.summary)
                .font(.subheadline)
            if surface.id == "widgets", let widgetFailure {
                FieldError(message: """
                Widgets can't show your progress in this install (code \(widgetFailure)). Everything else still works.
                """)
            }
            ForEach(surface.guides) { guide in
                disclosure(guide)
            }
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("surfaces.\(surface.id)")
    }

    private func disclosure(_ guide: Surface.Guide) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: Spacing.small) {
                if let warning = surface.warning {
                    Label {
                        Text(warning)
                            .accessibilityIdentifier("surfaces.\(surface.id).warning")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
                ForEach(Array(guide.steps.enumerated()), id: \.offset) { index, step in
                    Text("\(index + 1). \(step)")
                }
            }
            .font(.subheadline)
            .foregroundStyle(Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.small)
        } label: {
            Text(guide.title)
                .frame(minHeight: Style.target)
                .accessibilityIdentifier("surfaces.\(surface.id).steps.\(guide.title)")
        }
    }
}
