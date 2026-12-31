import SwiftUI

struct StoreErrorView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text("Fill can't open your data")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Something stopped the app from reading its storage. Try again, or restart your iPhone.")
                Text("Your data has not been deleted.").font(.headline)
                Button {
                    model.retry()
                } label: {
                    ProminentLabel(title: "Retry")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("storeError.retry")
                if let code = model.failureCode {
                    Text("Code: \(code)")
                        .font(.footnote)
                        .foregroundStyle(Style.secondaryText)
                }
            }
            .multilineTextAlignment(.center)
            .padding(Spacing.huge)
        }
        .background(Style.screen)
    }
}
