import AppIntents

struct FillShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogBottleIntent(),
            phrases: ["Log a bottle in \(.applicationName)"],
            shortTitle: "Log Bottle",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: LogBottleIntent(amount: .half, source: .shortcut),
            phrases: ["Log half a bottle in \(.applicationName)"],
            shortTitle: "Log Half Bottle",
            systemImageName: "drop.halffull"
        )
    }
}
