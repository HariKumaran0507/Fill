import ActivityKit
import FillCore
import Foundation
import os

struct RunningActivity: Sendable {
    let id: String
    let startedAt: Date
    /// False once ended, though it may still be on the Lock Screen.
    let isLive: Bool
    /// Scheduled and not yet started; `startedAt` is then when it will.
    var isPending = false
    var state: FillActivityAttributes.ContentState?
}

/// The parts of ActivityKit that Fill uses, so tests can fake them.
protocol LiveActivityClient: Sendable {
    func areEnabled() async -> Bool
    func activities() async -> [RunningActivity]
    func start(_ state: FillActivityAttributes.ContentState, startedAt: Date) async throws
    func update(id: String, state: FillActivityAttributes.ContentState) async
    /// Has the system start it at `start` with the app closed. Does nothing before iOS 26.
    func schedule(_ state: FillActivityAttributes.ContentState, at start: Date) async throws
    /// With a `final` state it lingers briefly; without one it goes at once.
    func end(id: String, final: FillActivityAttributes.ContentState?) async
}

/// Nonisolated, so an `Activity`, which is not `Sendable`, never leaves the method that found it.
struct SystemActivityClient: LiveActivityClient {
    func areEnabled() async -> Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func activities() async -> [RunningActivity] {
        Activity<FillActivityAttributes>.activities.map { activity -> RunningActivity in
            let isPending = Self.isPending(activity.activityState)
            let isOver = activity.activityState == .ended || activity.activityState == .dismissed
            return RunningActivity(
                id: activity.id,
                startedAt: activity.attributes.startedAt,
                isLive: !isPending && !isOver,
                isPending: isPending,
                state: activity.content.state
            )
        }
    }

    private static func isPending(_ state: ActivityState) -> Bool {
        if #available(iOS 26.0, *) { return state == .pending }
        return false
    }

    func schedule(_ state: FillActivityAttributes.ContentState, at start: Date) async throws {
        guard #available(iOS 26.0, *) else { return }
        let alert = AlertConfiguration(
            title: "Good morning",
            body: "Today's goal: \(Format.number(state.targetBottles)) bottles",
            sound: .named("nudge-soft.caf")
        )
        _ = try Activity.request(
            attributes: FillActivityAttributes(startedAt: start),
            content: ActivityContent(state: state, staleDate: state.cutoff),
            pushType: nil,
            style: .standard,
            alertConfiguration: alert,
            start: start
        )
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
    /// A drink this close to wake starts the day. An earlier one, such as at bedtime, waits for the wake start,
    /// because iOS ends an activity after about 8 hours.
    nonisolated static let earlyStart: TimeInterval = 3 * 3600
    /// The undo window plus time for the tap to arrive.
    static let lateUndoLimit = FillActivityAttributes.ContentState.undoWindow + 4

    private struct Request {
        /// Nil before setup.
        let state: FillActivityAttributes.ContentState?
        /// The next wake's; nil before setup.
        let morning: FillActivityAttributes.ContentState?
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
    /// `morning` is scheduled to start at its wake time.
    @discardableResult
    func submit(
        _ state: FillActivityAttributes.ContentState?,
        morning: FillActivityAttributes.ContentState? = nil,
        mayRestart: Bool,
        now: Date
    ) -> Task<Void, Never> {
        let restart = mayRestart || next?.mayRestart == true
        next = Request(state: state, morning: morning, now: now, mayRestart: restart)
        let task = worker ?? Task { await drain() }
        worker = task
        scheduleExpiry(of: state, morning: morning, now: now)
        return task
    }

    // shortcut: if iOS suspends the app within the undo window, Undo stays until the next change or
    // foreground (a late tap deletes nothing). A push update would be needed to remove it on time.
    private func scheduleExpiry(
        of state: FillActivityAttributes.ContentState?,
        morning: FillActivityAttributes.ContentState?,
        now: Date
    ) {
        expiry?.cancel()
        expiry = nil
        guard var plain = state, let until = plain.lastLog?.undoUntil else { return }
        plain.lastLog = nil
        let sleep = self.sleep
        expiry = Task { [weak self, plain, morning] in
            do {
                try await sleep(.seconds(until.timeIntervalSince(now)))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.submit(plain, morning: morning, mayRestart: false, now: until)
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
        await applyToday(request, to: all.filter { !$0.isPending })
        await syncMorning(request.morning, pending: all.filter(\.isPending), now: request.now)
    }

    private func applyToday(_ request: Request, to all: [RunningActivity]) async {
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

    /// Leaves exactly one scheduled for the next wake. iOS can refuse from the background, so the old one
    /// goes only once the new one is in.
    private func syncMorning(
        _ morning: FillActivityAttributes.ContentState?,
        pending: [RunningActivity],
        now: Date
    ) async {
        guard let morning, morning.wake > now else {
            await end(pending)
            return
        }
        guard await client.areEnabled() else { return }
        if let kept = pending.first(where: { $0.startedAt == morning.wake && $0.state == morning }) {
            await end(pending.filter { $0.id != kept.id })
            return
        }
        do {
            try await client.schedule(morning, at: morning.wake)
        } catch {
            Self.logger.error("Live Activity was not scheduled: \(error.localizedDescription, privacy: .public)")
            // Updating is allowed where scheduling is not.
            if let old = pending.first(where: { $0.startedAt == morning.wake }) {
                await client.update(id: old.id, state: morning)
            }
            return
        }
        await end(pending)
    }

    /// Past the cutoff, or a day that has not begun. A met goal ends differently.
    private func isOver(_ state: FillActivityAttributes.ContentState, now: Date) -> Bool {
        guard !state.isGoalMet else { return false }
        return now >= state.cutoff || Self.waitsForWake(state.wake, logged: state.loggedBottles, now: now)
    }

    nonisolated static func waitsForWake(_ wake: Date, logged: Double, now: Date) -> Bool {
        now < wake && (logged == 0 || wake.timeIntervalSince(now) > earlyStart)
    }

    private func end(_ activities: [RunningActivity]) async {
        for activity in activities {
            await client.end(id: activity.id, final: nil)
        }
    }
}
