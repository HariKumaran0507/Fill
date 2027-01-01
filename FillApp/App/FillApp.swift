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

enum AppTab {
    case today, shortcuts, week
}

private struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .preferredColorScheme(model.options.isDark ? .dark : nil)
            .onChange(of: scenePhase, initial: true) { _, newPhase in
                if newPhase == .active {
                    Task { await model.refresh() }
                } else if newPhase == .background {
                    model.stopRefreshing()
                }
            }
            .onOpenURL { url in
                if url.scheme == "fill", url.host() == "today" {
                    model.tab = .today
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
        case .ready: tabs
        case .failed: StoreErrorView(model: model)
        }
    }

    private var tabs: some View {
        TabView(selection: $model.tab) {
            Tab("Today", systemImage: "drop.fill", value: AppTab.today) {
                TodayView(model: model)
            }
            Tab("Shortcuts", systemImage: "square.grid.2x2", value: AppTab.shortcuts) {
                SurfacesView(model: model)
            }
            Tab("Week", systemImage: "chart.bar.fill", value: AppTab.week) {
                WeekView(model: model)
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { isShown in if !isShown { model.errorMessage = nil } }
        )
    }
}
