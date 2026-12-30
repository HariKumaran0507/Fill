import SwiftUI

@main
struct FillApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            RootView(model: .shared)
        }
    }
}

private struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .onChange(of: scenePhase, initial: true) { _, newPhase in
                if newPhase == .active {
                    Task { await model.refresh() }
                } else if newPhase == .background {
                    model.stopRefreshing()
                }
            }
            .alert("Something went wrong", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .onboarding: SetupView(model: model)
        case .ready: TodayView(model: model)
        case .failed: StoreErrorView(model: model)
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isShown in if !isShown { model.errorMessage = nil } }
        )
    }
}
