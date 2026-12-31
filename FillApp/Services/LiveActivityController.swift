import ActivityKit
import FillCore
import Foundation
import os

struct RunningActivity: Sendable {
    let id: String
    let startedAt: Date
    /// False once ended, though it may still be on the Lock Screen.
    let isLive: Bool
}

/// The parts of ActivityKit that Fill uses, so tests can fake them.
protocol LiveActivityClient: Sendable {
    func areEnabled() async -> Bool
    func activities() async -> [RunningActivity]
    func start(_ state: FillActivityAttributes.ContentState, startedAt: Date) async throws
    func update(id: String, state: FillActivityAttributes.ContentState) async
    /// With a `final` state it lingers briefly; without one it goes at once.
    func end(id: String, final: FillActivityAttributes.ContentState?) async
}

/// Nonisolated, so an `Activity`, which is not `Sendable`, never leaves the method that found it.
struct SystemActivityClient: LiveActivityClient {
    func areEnabled() async -> Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func activities() async -> [RunningActivity] {
        Activity<FillActivityAttributes>.activities.map {
            RunningActivity(
                id: $0.id,
                startedAt: $0.attributes.startedAt,
                isLive: $0.activityState != .ended && $0.activityState != .dismissed
            )
        }
    }

    func start(_ state: FillActivityAttributes.ContentState, startedAt: Date) async throws {
        _ = try Activity.request(
            attributes: FillActivityAttributes(startedAt: startedAt),
            content: ActivityContent(state: state, staleDate: state.cutoff),
            pushType: nil
        )
    }

    func update(id: String, state: FillActivityAttributes.ContentState) async {
        let found = Activity<FillActivityAttributes>.activities.first { $0.id == id }
        await found?.update(ActivityContent(state: state, staleDate: state.cutoff))
    }

    func end(id: String, final: FillActivityAttributes.ContentState?) async {
        let found = Activity<FillActivityAttributes>.activities.first { $0.id == id }
        await found?.end(
            final.map { ActivityContent(state: $0, staleDate: nil) },
            dismissalPolicy: final == nil ? .immediate : .after(Date().addingTimeInterval(120))
        )
    }
}

extension FillActivityAttributes.ContentState {
    init(_ today: TodaySnapshot, now: Date) {
        let undoable = today.drinks.first.flatMap { drink -> FillActivityAttributes.LastLog? in
            let until = drink.timestamp.addingTimeInterval(Self.undoWindow)
            guard until > now else { return nil }
            let label = "+\(Format.number(drink.bottles))"
            return FillActivityAttributes.LastLog(id: drink.id.uuidString, label: label, undoUntil: until)
        }
        self.init(
            loggedBottles: today.pace.loggedBottles,
            targetBottles: today.target.bottles,
            bottleOz: today.target.bottleOz,
            wake: today.window.wake,
            cutoff: today.window.cutoffStart,
            lastLog: undoable
        )
    }
}

/// Keeps at most one Live Activity in step with the store. Nothing here can affect a log.
@MainActor final class LiveActivityController {
    static let restartAge: TimeInterval = 4 * 3600
    /// The undo window plus time for the tap to arrive.
    static let lateUndoLimit = FillActivityAttributes.ContentState.undoWindow + 4

    private struct Request {
        /// Nil before setup.
        let state: FillActivityAttributes.ContentState?
        let now: Date
        let mayRestart: Bool
    }

    private static let logger = Logger(subsystem: "com.harikumaran0507.fill", category: "LiveActivity")

    private let client: any LiveActivityClient
    private let sleep: @Sendable (Duration) async throws -> Void
    private var next: Request?
    private(set) var worker: Task<Void, Never>?
    private(set) var expiry: Task<Void, Never>?

    init(
        client: any LiveActivityClient,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.client = client
        self.sleep = sleep
    }

    /// Queues `state` at once, replacing any not yet applied, so an older one never lands after a newer one.
    /// The task ends once the system has the newest. `mayRestart` is for a log made where iOS allows a start.
    @discardableResult
    func submit(_ state: FillActivityAttributes.ContentState?, mayRestart: Bool, now: Date) -> Task<Void, Never> {
        next = Request(state: state, now: now, mayRestart: mayRestart || next?.mayRestart == true)
        let task = worker ?? Task { await drain() }
        worker = task
        scheduleExpiry(of: state, now: now)
        return task
    }

    // shortcut: if iOS suspends the app within the undo window, Undo stays until the next change or
    // foreground (a late tap deletes nothing). A push update would be needed to remove it on time.
    private func scheduleExpiry(of state: FillActivityAttributes.ContentState?, now: Date) {
        expiry?.cancel()
        expiry = nil
        guard var plain = state, let until = plain.lastLog?.undoUntil else { return }
        plain.lastLog = nil
        let sleep = self.sleep
        expiry = Task { [weak self, plain] in
            do {
                try await sleep(.seconds(until.timeIntervalSince(now)))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.submit(plain, mayRestart: false, now: until)
        }
    }

    private func drain() async {
        while let request = next {
            next = nil
            await apply(request)
        }
        worker = nil
    }

    private func apply(_ request: Request) async {
        let all = await client.activities()
        let current = all.filter(\.isLive).max { $0.startedAt < $1.startedAt }
        let now = request.now
        guard let state = request.state, !isOver(state, now: now) else {
            await end(all)
            return
        }
        if state.isGoalMet {
            guard let current else { return }
            var ending = state
            ending.lastLog = nil
            await end(all.filter { $0.isLive && $0.id != current.id })
            await client.end(id: current.id, final: ending)
            return
        }
        guard await client.areEnabled() else { return }
        if let current, !(request.mayRestart && now.timeIntervalSince(current.startedAt) > Self.restartAge) {
            await end(all.filter { $0.id != current.id })
            await client.update(id: current.id, state: state)
        } else {
            await end(all)
            do {
                try await client.start(state, startedAt: now)
            } catch {
                Self.logger.error("Live Activity did not start: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Past the cutoff, or a day that has not begun. A met goal ends differently.
    private func isOver(_ state: FillActivityAttributes.ContentState, now: Date) -> Bool {
        guard !state.isGoalMet else { return false }
        return now >= state.cutoff || (now < state.wake && state.loggedBottles == 0)
    }

    private func end(_ activities: [RunningActivity]) async {
        for activity in activities {
            await client.end(id: activity.id, final: nil)
        }
    }
}
