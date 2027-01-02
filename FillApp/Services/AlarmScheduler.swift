import ActivityKit
import AlarmKit
import Foundation
import Observation
import os
import SwiftUI

struct AlarmRequest: Equatable, Sendable {
    let fireDate: Date
    let title: String
    let drankTitle: String
}

enum AlarmPermission {
    case notAsked, allowed, denied
}

/// The parts of AlarmManager that Fill uses, so tests can fake them.
@MainActor protocol AlarmClient {
    var isSupported: Bool { get }
    var permission: AlarmPermission { get }
    func requestPermission() async throws -> Bool
    /// Cancels every alarm that is not ringing.
    func removeScheduled()
    func stopRinging()
    func schedule(_ request: AlarmRequest) async throws
}

@available(iOS 26.0, *)
nonisolated struct FillAlarmMetadata: AlarmMetadata {}

/// iOS 26.1 is the first with an alert that needs no custom stop button.
struct LiveAlarmClient: AlarmClient {
    private static let log = Logger(subsystem: "com.harikumaran0507.fill", category: "alarm")

    var isSupported: Bool {
        if #available(iOS 26.1, *) { return true }
        return false
    }

    var permission: AlarmPermission {
        guard #available(iOS 26.1, *) else { return .notAsked }
        switch AlarmManager.shared.authorizationState {
        case .authorized: return .allowed
        case .notDetermined: return .notAsked
        default: return .denied
        }
    }

    func requestPermission() async throws -> Bool {
        guard #available(iOS 26.1, *) else { return false }
        return try await Self.authorize()
    }

    func removeScheduled() {
        guard #available(iOS 26.1, *) else { return }
        forEachAlarm(ringing: false) { try AlarmManager.shared.cancel(id: $0) }
    }

    func stopRinging() {
        guard #available(iOS 26.1, *) else { return }
        forEachAlarm(ringing: true) { try AlarmManager.shared.stop(id: $0) }
    }

    func schedule(_ request: AlarmRequest) async throws {
        guard #available(iOS 26.1, *) else { return }
        try await Self.add(request)
    }

    @available(iOS 26.1, *)
    private func forEachAlarm(ringing: Bool, _ act: (UUID) throws -> Void) {
        do {
            for alarm in try AlarmManager.shared.alarms where (alarm.state == .alerting) == ringing {
                do {
                    try act(alarm.id)
                } catch {
                    Self.log.error("Couldn't end an alarm: \(error.localizedDescription)")
                }
            }
        } catch {
            Self.log.error("Couldn't read alarms: \(error.localizedDescription)")
        }
    }

    // Nonisolated, so the non-Sendable manager never crosses from the main actor.
    @available(iOS 26.1, *)
    private nonisolated static func authorize() async throws -> Bool {
        try await AlarmManager.shared.requestAuthorization() == .authorized
    }

    @available(iOS 26.1, *)
    private nonisolated static func add(_ request: AlarmRequest) async throws {
        let drank = AlarmButton(text: "\(request.drankTitle)", textColor: .white, systemImageName: "drop.fill")
        let alert = AlarmPresentation.Alert(
            title: "\(request.title)",
            secondaryButton: drank,
            secondaryButtonBehavior: .custom
        )
        let attributes = AlarmAttributes<FillAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: FillAlarmMetadata(),
            tintColor: Color.accentColor
        )
        // A silent sound leaves only the vibration.
        let configuration = AlarmManager.AlarmConfiguration<FillAlarmMetadata>.alarm(
            schedule: .fixed(request.fireDate),
            attributes: attributes,
            stopIntent: nil,
            secondaryIntent: LogBottleIntent(amount: .full, source: .alarm),
            sound: .named("nudge-silent.caf")
        )
        _ = try await AlarmManager.shared.schedule(id: UUID(), configuration: configuration)
    }
}

/// Turns a missed nudge into an alarm, when the user asks for it.
@MainActor @Observable final class AlarmScheduler {
    enum State: Equatable {
        case off, active, denied
        /// The error's domain and code.
        case failed(String)
    }

    private static let key = "missedNudgeAlarm"

    private(set) var state = State.off
    /// The user's choice; stays on while permission is missing, so allowing it in Settings is enough.
    private(set) var isEnabled = false
    private(set) var isRequesting = false
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let client: any AlarmClient
    @ObservationIgnored private let defaults: UserDefaults

    var isSupported: Bool { client.isSupported }

    init(client: any AlarmClient = LiveAlarmClient(), defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        guard client.isSupported else { return }
        isEnabled = defaults.bool(forKey: Self.key)
        if isEnabled { state = client.permission == .allowed ? .active : .denied }
    }

    func setEnabled(_ isOn: Bool) async {
        guard isOn else {
            defaults.set(false, forKey: Self.key)
            isEnabled = false
            state = .off
            clearScheduled()
            stopRinging()
            onChange?()
            return
        }
        guard !isRequesting, client.isSupported else { return }
        isRequesting = true
        defer { isRequesting = false }
        let isAllowed: Bool
        do {
            isAllowed = try await client.requestPermission()
        } catch {
            state = .failed(Self.code(error))
            return
        }
        defaults.set(true, forKey: Self.key)
        isEnabled = true
        state = isAllowed ? .active : .denied
        onChange?()
    }

    /// Begins every new plan, so an earlier failure is forgotten here and not by a later success.
    func clearScheduled() {
        if isEnabled, case .failed = state { state = .active }
        client.removeScheduled()
    }

    func stopRinging() {
        client.stopRinging()
    }

    /// False means no alarm was set, so the caller sends a normal notification.
    func schedule(_ request: AlarmRequest) async -> Bool {
        guard isEnabled, client.isSupported else { return false }
        guard client.permission == .allowed else {
            state = .denied
            return false
        }
        do {
            try await client.schedule(request)
        } catch {
            if isEnabled { state = .failed(Self.code(error)) }
            return false
        }
        // The switch may have been turned off during the call.
        guard isEnabled else {
            clearScheduled()
            return false
        }
        if state == .denied { state = .active }
        return true
    }

    private static func code(_ error: any Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }
}
