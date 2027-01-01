import Foundation

/// Debug-only launch arguments for UI tests. Release builds always get the defaults.
struct LaunchOptions: Sendable {
    var now: Date?
    var inMemory = false
    var onboarded = false
    var timeZone: TimeZone?
    var storeFails = false
    var isDark = false
    var notifications: AppModel.NotificationState?
    var isMuted = false
    var drankYesterday = false
    var logMinutesAgo: [Int] = []

    static var current: LaunchOptions {
        #if DEBUG
        return parse(ProcessInfo.processInfo.arguments)
        #else
        return LaunchOptions()
        #endif
    }

    #if DEBUG
    private static func parse(_ arguments: [String]) -> LaunchOptions {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        var options = LaunchOptions()
        options.now = value(after: "-uiTestNow").flatMap { ISO8601DateFormatter().date(from: $0) }
        options.inMemory = arguments.contains("-uiTestInMemory")
        options.onboarded = arguments.contains("-uiTestOnboarded")
        options.timeZone = value(after: "-uiTestTimeZone").flatMap { TimeZone(identifier: $0) }
        options.storeFails = arguments.contains("-uiTestStoreFails")
        options.isDark = arguments.contains("-uiTestDark")
        options.notifications = switch value(after: "-uiTestNotifications") {
        case "allowed": .allowed
        case "denied": .denied
        default: nil
        }
        options.isMuted = arguments.contains("-uiTestMuted")
        options.drankYesterday = arguments.contains("-uiTestDrankYesterday")
        options.logMinutesAgo = value(after: "-uiTestLogs")?.split(separator: ",").compactMap { Int($0) } ?? []
        return options
    }
    #endif
}
