import FillCore
import Foundation
import Testing

private struct Run {
    let label: String
    let input: PlanInput
    let nudges: [PlannedNudge]

    var today: [PlannedNudge] {
        nudges.filter { $0.fireDate < input.tomorrowWindow.start }
    }
}

private enum Sweep {
    static let schedules = [
        Fix.schedule(), Fix.schedule(wake: 540, sleep: 60), Fix.schedule(wake: 600, sleep: 180),
        Fix.schedule(wake: 1320, sleep: 840), Fix.schedule(sleep: 0)
    ]
    static let targets: [Double] = [2, 4.5, 8]
    static let offsets = [-60, 0, 10, 90, 300, 600, 800, 900]

    static func runs() -> [Run] {
        var runs: [Run] = []
        for (index, schedule) in schedules.enumerated() {
            for bottles in targets {
                for offset in offsets {
                    runs += variants(index, schedule, bottles, offset)
                }
            }
        }
        return runs
    }

    private static func variants(_ index: Int, _ schedule: Schedule, _ bottles: Double, _ offset: Int) -> [Run] {
        let window = Fix.window(day: 15, schedule: schedule)
        let now = window.wake.addingTimeInterval(Double(offset * 60 + 30))
        func logged(_ minutes: Int, _ amount: Double) -> LogEntry {
            Fix.log(window.wake.addingTimeInterval(Double(minutes) * 60), amount)
        }
        let patterns = [[], [logged(5, 1)], [logged(5, 1), logged(200, 2)], [logged(5, bottles)]]
        let muteEnd: Date? = now < window.cutoffStart ? min(now.addingTimeInterval(7200), window.cutoffStart) : nil
        var runs: [Run] = []
        for (pattern, entries) in patterns.enumerated() {
            let logs = entries.filter { $0.timestamp <= now }
            for mutedUntil in [nil, muteEnd] {
                var input = PlanInput(
                    now: now,
                    window: window,
                    tomorrowWindow: Fix.window(day: 16, schedule: schedule),
                    logs: logs,
                    target: Fix.target(bottles),
                    tomorrowTarget: Fix.target(bottles),
                    mutedUntil: mutedUntil,
                    history: []
                )
                let label = "s\(index) t\(bottles) +\(offset)m p\(pattern) muted \(mutedUntil != nil)"
                runs.append(Run(label: label, input: input, nudges: NotificationPlanner.plan(input)))
                // With no log or mute since wake, earlier nudges are still in the history.
                if logs.isEmpty && mutedUntil == nil {
                    var atWake = input
                    atWake.now = window.wake
                    input.history = NotificationPlanner.plan(atWake).filter { $0.fireDate <= now }
                    let replanned = NotificationPlanner.plan(input)
                    runs.append(Run(label: label + " history", input: input, nudges: replanned))
                }
            }
        }
        return runs
    }
}

struct PlannerPropertyTests {
    /// Fails for every run that has no nudge at all (tomorrow's anchor is always due) or breaks the rule.
    private func check(_ rule: (Run) -> Bool) {
        let broken = Sweep.runs().filter { $0.nudges.isEmpty || !rule($0) }.map(\.label)
        #expect(broken.isEmpty, "\(broken.count) runs, first: \(broken.prefix(5))")
    }

    @Test func todayStaysBeforeCutoffAndAfterMute() {
        check { run in
            run.today.allSatisfy { nudge in
                nudge.fireDate < run.input.window.cutoffStart
                    && nudge.fireDate >= (run.input.mutedUntil ?? .distantPast)
            }
        }
    }

    @Test func nothingWithinTwentyMinutes() {
        check { run in
            run.nudges.allSatisfy { $0.fireDate >= run.input.now.addingTimeInterval(1200) }
        }
    }

    @Test func tomorrowAnchorAlwaysPresent() {
        check { run in
            let anchor = PlannedNudge(
                fireDate: run.input.tomorrowWindow.wake.addingTimeInterval(1800),
                ordinal: .first,
                isAnchor: true
            )
            return run.nudges.contains(anchor)
        }
    }

    @Test func spellsAlternate() {
        check { run in
            zip(run.nudges, run.nudges.dropFirst()).allSatisfy { previous, next in
                if previous.ordinal == .followUp {
                    return next.ordinal == .first
                }
                return next.ordinal == .followUp || next.isAnchor
            }
        }
    }

    @Test func atLeastThirtyMinutesApart() {
        check { run in
            zip(run.nudges, run.nudges.dropFirst()).allSatisfy { previous, next in
                next.fireDate.timeIntervalSince(previous.fireDate) >= 1800
            }
        }
    }

    @Test func atMostSevenPending() {
        check { $0.nudges.count <= 7 }
    }

    @Test func onlyAnchorsFireOnPace() {
        check { run in
            run.nudges.allSatisfy { $0.isAnchor || isBehind($0, run.input) }
        }
    }

    private func isBehind(_ nudge: PlannedNudge, _ input: PlanInput) -> Bool {
        let isToday = nudge.fireDate < input.tomorrowWindow.start
        let window = isToday ? input.window : input.tomorrowWindow
        let target = isToday ? input.target : input.tomorrowTarget
        let logged = isToday ? input.logs.reduce(0) { $0 + $1.ounces } / target.bottleOz : 0
        let elapsed = nudge.fireDate.timeIntervalSince(window.wake)
        let span = window.cutoffStart.timeIntervalSince(window.wake)
        let expected = min(target.bottles, max(0, elapsed / span * target.bottles))
        return logged - expected < -0.35
    }
}
