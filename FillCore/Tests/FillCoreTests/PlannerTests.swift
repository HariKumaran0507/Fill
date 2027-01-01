import FillCore
import Foundation
import Testing

struct PlannerTests {
    private func plan(
        _ now: Date,
        logs: [LogEntry] = [],
        mutedUntil: Date? = nil,
        history: [PlannedNudge] = [],
        schedule: Schedule = Fix.schedule()
    ) -> [PlannedNudge] {
        NotificationPlanner.plan(PlanInput(
            now: now,
            window: Fix.window(day: 15, schedule: schedule),
            tomorrowWindow: Fix.window(day: 16, schedule: schedule),
            logs: logs,
            target: Fix.target(),
            tomorrowTarget: Fix.target(),
            mutedUntil: mutedUntil,
            history: history
        ))
    }

    private func first(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> PlannedNudge {
        PlannedNudge(fireDate: Fix.june(day, hour, minute), ordinal: .first, isAnchor: false)
    }

    private func followUp(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> PlannedNudge {
        PlannedNudge(fireDate: Fix.june(day, hour, minute), ordinal: .followUp, isAnchor: false)
    }

    private func anchor(_ hour: Int, _ minute: Int = 0, day: Int = 16) -> PlannedNudge {
        PlannedNudge(fireDate: Fix.june(day, hour, minute), ordinal: .first, isAnchor: true)
    }

    /// The first seven nudges of a day with no logs, on the default schedule.
    private var tomorrowOnly: [PlannedNudge] {
        [
            anchor(8), followUp(8, 38, day: 16),
            first(11, 36, day: 16), followUp(12, 6, day: 16),
            first(14, 18, day: 16), followUp(14, 48, day: 16),
            first(16, 24, day: 16)
        ]
    }

    @Test func workedExample() {
        #expect(plan(Fix.june(15, 7, 30)) == [
            anchor(8, day: 15), followUp(8, 38),
            first(11, 36), followUp(12, 6),
            first(14, 18), followUp(14, 48),
            anchor(8)
        ])
    }

    @Test func lateAnchorRoundsUpToAWholeMinute() {
        let result = plan(Fix.june(15, 7, 45, second: 30))
        #expect(result.first == anchor(8, 6, day: 15))
    }

    @Test func noAnchorFromWakePlusThirty() {
        #expect(plan(Fix.june(15, 8)) == [
            first(10, 30), followUp(11),
            first(13, 27), followUp(13, 57),
            first(15, 44), followUp(16, 14),
            anchor(8)
        ])
    }

    @Test func countsIntervalFromLastLog() {
        let logs = [Fix.log(Fix.june(15, 8, 40)), Fix.log(Fix.june(15, 12, 30))]
        #expect(plan(Fix.june(15, 14, 30), logs: logs) == [
            first(15, 30), followUp(16),
            first(18, 24), followUp(18, 54),
            first(20, 8), followUp(20, 38),
            anchor(8)
        ])
    }

    @Test func wellAheadWaitsForCrossing() {
        let logs = [Fix.log(Fix.june(15, 9), 3)]
        #expect(plan(Fix.june(15, 9, 1), logs: logs) == [
            first(18, 18), followUp(18, 48),
            first(20, 56), followUp(21, 26),
            first(21, 56),
            anchor(8), followUp(8, 38, day: 16)
        ])
    }

    @Test func nothingBeforeMuteEnds() {
        #expect(plan(Fix.june(15, 12), mutedUntil: Fix.june(15, 14)) == [
            first(14), followUp(14, 30),
            first(16, 10), followUp(16, 40),
            first(17, 51), followUp(18, 21),
            anchor(8)
        ])
    }

    @Test func mutedToCutoffLeavesOnlyTomorrow() {
        #expect(plan(Fix.june(15, 21), mutedUntil: Fix.june(15, 22)) == tomorrowOnly)
    }

    @Test func goalMetLeavesOnlyTomorrow() {
        let logs = [Fix.log(Fix.june(15, 15), 4.5)]
        #expect(plan(Fix.june(15, 15), logs: logs) == tomorrowOnly)
    }

    @Test func deliveredFirstGetsItsFollowUp() {
        // The follow-up in history is still in the future, so it is ignored.
        let history = [anchor(8, day: 15), followUp(8, 38)]
        #expect(plan(Fix.june(15, 8, 5), history: history) == [
            followUp(8, 38),
            first(11, 36), followUp(12, 6),
            first(14, 18), followUp(14, 48),
            first(16, 24),
            anchor(8)
        ])
    }

    @Test func twoDeliveredMoveToNextSlot() {
        let history = [anchor(8, day: 15), followUp(8, 38)]
        #expect(plan(Fix.june(15, 9), history: history) == [
            first(11, 36), followUp(12, 6),
            first(14, 18), followUp(14, 48),
            first(16, 24), followUp(16, 54),
            anchor(8)
        ])
    }

    @Test func onlyNudgesSinceTheLastLogOrMuteCount() {
        let history = [first(12), followUp(12, 30)]
        let now = Fix.june(15, 12, 35)
        let early = [Fix.log(Fix.june(15, 9))]
        let late = early + [Fix.log(Fix.june(15, 12, 33), 0.5)]
        // The later log starts a new spell. Without it, as after an undo, both nudges still count.
        #expect(plan(now, logs: late, history: history) == plan(now, logs: late))
        #expect(plan(now, logs: early, history: history).first?.fireDate ?? now >= Fix.june(15, 14))
        #expect(plan(now, logs: early).first == first(12, 55))
        let muteEnd = Fix.june(15, 12, 34)
        #expect(plan(now, mutedUntil: muteEnd, history: history) == plan(now, mutedUntil: muteEnd))
    }

    @Test func lateFollowUpRespectsTwentyMinutes() {
        let result = plan(Fix.june(15, 12), history: [anchor(8, day: 15)])
        #expect(result.first == followUp(12, 20))
    }

    @Test func overnightPlansPastMidnight() {
        let logs = [Fix.log(Fix.june(15, 22), 3)]
        let schedule = Fix.schedule(wake: 600, sleep: 180)
        #expect(plan(Fix.june(15, 22, 1), logs: logs, schedule: schedule) == [
            first(0, 19, day: 16), followUp(0, 49, day: 16), first(1, 19, day: 16),
            anchor(10, 30), followUp(11, 13, day: 16),
            first(14, 13, day: 16), followUp(14, 43, day: 16)
        ])
    }
}
