import FillCore
import Foundation
import UserNotifications

/// The parts of UNUserNotificationCenter that Fill uses, so tests can fake them.
@MainActor protocol NotificationCenterClient {
    func setCategories(_ categories: Set<UNNotificationCategory>)
    func removeAllPending()
    func add(_ request: UNNotificationRequest) async throws
    func removeAllDelivered()
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async throws -> Bool
}

/// Completion handlers are `@Sendable` so they do not inherit the main actor: iOS calls them elsewhere.
struct LiveNotificationCenter: NotificationCenterClient {
    func setCategories(_ categories: Set<UNNotificationCategory>) {
        UNUserNotificationCenter.current().setNotificationCategories(categories)
    }

    func removeAllPending() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            UNUserNotificationCenter.current().add(request) { @Sendable error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func removeAllDelivered() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { @Sendable settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, any Error>) in
            let center = UNUserNotificationCenter.current()
            center.requestAuthorization(options: [.alert, .sound]) { @Sendable granted, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: granted)
                }
            }
        }
    }
}

/// The only place that touches pending notifications.
@MainActor final class NotificationScheduler {
    static let categoryID = "NUDGE"
    static let logFullID = "LOG_FULL"
    static let muteID = "MUTE_2H"

    private let center: any NotificationCenterClient
    private let alarms: AlarmScheduler?
    private var next: NudgeSchedule?
    private var worker: Task<(any Error)?, Never>?

    init(center: any NotificationCenterClient, alarms: AlarmScheduler? = nil) {
        self.center = center
        self.alarms = alarms
    }

    /// Queues `schedule` at once, replacing any not yet applied. The task ends when the queue is empty
    /// and yields the last add failure.
    func submit(_ schedule: NudgeSchedule) -> Task<(any Error)?, Never> {
        next = schedule
        if let worker { return worker }
        let task = Task { await drain() }
        worker = task
        return task
    }

    func reschedule(_ schedule: NudgeSchedule) async throws {
        if let error = await submit(schedule).value { throw error }
    }

    func clearDelivered() {
        center.removeAllDelivered()
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.authorizationStatus()
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization()
    }

    private func drain() async -> (any Error)? {
        var failure: (any Error)?
        while let schedule = next {
            next = nil
            failure = await apply(schedule)
        }
        worker = nil
        return failure
    }

    private func apply(_ schedule: NudgeSchedule) async -> (any Error)? {
        center.setCategories([Self.category(bottleOz: schedule.bottleOz, metric: schedule.usesMetric)])
        let status = await center.authorizationStatus()
        center.removeAllPending()
        alarms?.clearScheduled()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return nil }
        var failure: (any Error)?
        // A newer schedule makes the rest of this one pointless.
        for item in schedule.requests where next == nil {
            // A missed nudge rings instead, and falls back to a notification if it cannot.
            if item.nudge.ordinal == .followUp,
               await alarms?.schedule(Self.alarm(for: item, in: schedule)) == true {
                continue
            }
            do {
                try await center.add(Self.request(for: item, in: schedule))
            } catch {
                failure = error
            }
        }
        return failure
    }

    private static func drankTitle(bottleOz: Double, metric: Bool) -> String {
        "Drank +\(Format.volumeField(bottleOz, metric: metric)) \(Format.unit(metric: metric))"
    }

    private static func alarm(for item: NudgeRequest, in schedule: NudgeSchedule) -> AlarmRequest {
        AlarmRequest(
            fireDate: item.nudge.fireDate,
            title: item.title,
            drankTitle: drankTitle(bottleOz: schedule.bottleOz, metric: schedule.usesMetric)
        )
    }

    private static func category(bottleOz: Double, metric: Bool) -> UNNotificationCategory {
        let title = drankTitle(bottleOz: bottleOz, metric: metric)
        return UNNotificationCategory(
            identifier: categoryID,
            actions: [
                UNNotificationAction(identifier: logFullID, title: title, options: []),
                UNNotificationAction(identifier: muteID, title: "Mute 2 hrs", options: [])
            ],
            intentIdentifiers: [],
            options: []
        )
    }

    /// Bundled chimes, made by scripts/make_sounds.py.
    static func soundName(for ordinal: PlannedNudge.Ordinal, intensity: NudgeIntensity) -> String {
        intensity == .standard && ordinal == .followUp ? "nudge-firm.caf" : "nudge-soft.caf"
    }

    private static func request(for item: NudgeRequest, in schedule: NudgeSchedule) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        let sound = soundName(for: item.nudge.ordinal, intensity: schedule.intensity)
        content.sound = UNNotificationSound(named: UNNotificationSoundName(sound))
        content.categoryIdentifier = categoryID
        content.interruptionLevel = schedule.allowsTimeSensitive ? .timeSensitive : .active

        // Nudges are instants. UTC components keep them so across time-zone and daylight-saving changes.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.nudge.fireDate)
        parts.calendar = calendar
        parts.timeZone = .gmt
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)

        let identifier = "nudge-\(Int(item.nudge.fireDate.timeIntervalSince1970))-\(item.nudge.ordinal.rawValue)"
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }
}
