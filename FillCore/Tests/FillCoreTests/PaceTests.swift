import FillCore
import Foundation
import Testing

struct PaceTests {
    /// Wake 7:30, cutoff 22:00: a span of 870 minutes.
    private let window = Fix.window(day: 15)

    private func minutesAfterWake(_ minutes: Int) -> Date {
        window.wake.addingTimeInterval(Double(minutes) * 60)
    }

    private func pace(
        _ now: Date,
        bottles: Double = 0,
        mutedUntil: Date? = nil,
        target: Target = Fix.target()
    ) -> Pace {
        let logs = bottles > 0 ? [Fix.log(window.wake, bottles)] : []
        return HydrationEngine.pace(logs: logs, target: target, window: window, mutedUntil: mutedUntil, now: now)
    }

    private func near(_ lhs: Double, _ rhs: Double) -> Bool {
        abs(lhs - rhs) < 0.0001
    }

    @Test func valuesAtMidSpan() {
        let result = pace(minutesAfterWake(435), bottles: 1)
        #expect(result.loggedOz == 24)
        #expect(near(result.loggedBottles, 1))
        #expect(near(result.expectedBottles, 2.25))
        #expect(near(result.deltaBottles, -1.25))
        #expect(near(result.remainingBottles, 3.5))
        #expect(near(result.remainingMinutes, 435))
        #expect(result.status == .behindPace)
    }

    @Test func expectedIsClampedToTarget() {
        let result = pace(Fix.june(15, 23))
        #expect(near(result.expectedBottles, 4.5))
    }

    @Test func beforeWakeIsOnPace() {
        let result = pace(Fix.june(15, 6))
        #expect(result.status == .onPace)
        #expect(result.expectedBottles == 0)
        #expect(near(result.remainingBottles, 4.5))
    }

    // Expected is 0.35 + logged at 261 minutes (behind) and 125.7 minutes (ahead).
    @Test func behindThreshold() {
        #expect(pace(minutesAfterWake(258), bottles: 1).status == .onPace)
        #expect(pace(minutesAfterWake(264), bottles: 1).status == .behindPace)
    }

    @Test func aheadThreshold() {
        #expect(pace(minutesAfterWake(123), bottles: 1).status == .ahead)
        #expect(pace(minutesAfterWake(128), bottles: 1).status == .onPace)
    }

    @Test func goalMetWithinTolerance() {
        #expect(pace(minutesAfterWake(60), bottles: 4.495).status == .goalMet)
        #expect(pace(minutesAfterWake(60), bottles: 4.48).status == .ahead)
    }

    @Test func goalMetBeatsQuietAndMuted() {
        let result = pace(Fix.june(15, 22, 30), bottles: 4.5, mutedUntil: Fix.june(15, 23))
        #expect(result.status == .goalMet)
        let daytime = pace(Fix.june(15, 12), bottles: 5, mutedUntil: Fix.june(15, 13))
        #expect(daytime.status == .goalMet)
    }

    @Test func quietBeatsMutedAndBehind() {
        #expect(pace(Fix.june(15, 22)).status == .quietWindow)
        #expect(pace(Fix.june(15, 22, 30), mutedUntil: Fix.june(15, 23)).status == .quietWindow)
    }

    @Test func mutedBeatsBehindAndAhead() {
        let until = Fix.june(15, 16)
        #expect(pace(Fix.june(15, 15), mutedUntil: until).status == .muted)
        #expect(pace(Fix.june(15, 9), bottles: 3, mutedUntil: until).status == .muted)
    }

    @Test func muteExpiresAtItsEnd() {
        let now = Fix.june(15, 15)
        #expect(pace(now, mutedUntil: now).status == .behindPace)
    }

    @Test func bottleSizeChangeKeepsOunces() {
        let logs = [Fix.log(Fix.june(15, 8)), Fix.log(Fix.june(15, 9))]
        let result = HydrationEngine.pace(
            logs: logs,
            target: Fix.target(3.5, bottle: 32),
            window: window,
            mutedUntil: nil,
            now: Fix.june(15, 10)
        )
        #expect(result.loggedOz == 48)
        #expect(near(result.loggedBottles, 1.5))
        #expect(near(result.remainingBottles, 2))
    }
}
