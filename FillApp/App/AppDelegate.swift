import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        IntentActions.log = { try await AppModel.shared.logFromIntent($0, source: $1) }
        IntentActions.undo = { try await AppModel.shared.undoFromIntent(logID: $0) }
        AppModel.shared.start()
        return true
    }
}

// Main-actor witnesses, so UIKit's completion handler also runs on the main thread.
extension AppDelegate: @preconcurrency UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await AppModel.shared.handleAction(response.actionIdentifier)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
