import FillCore
import Foundation
import Testing

@Suite struct WidgetTimelineTests {
    // June 10: wake 07:30, cutoff 22:00 (870 minutes later), rollover at midnight.
    private let window = Fix.window(day: 10)

    private func dates(
        _ now: Date,
        logs: [LogEntry] = [],
        mutedUntil: Date? = nil
    ) -> [Date] {
        WidgetTimeline.dates(now: now, window: window, target: Fix.target(5), logs: logs, mutedUntil: mutedUntil)
    }

    private func ticks(from now: Date, count: Int) -> [Date] {
        (1...count).map { now.addingTimeInterval(Double($0) * 1800) }
    }

    @Test func paceChangesFallOnWholeMinutes() {
        // 5 bottles is one per 174 minutes. With 1 logged: on pace from 0.65 (113.1 min),
        // behind after 1.35 (234.9 min).
        let now = Fix.june(10, 7, 30)
        var expected = [now] + ticks(from: now, count: 28)
        expected += [Fix.june(10, 9, 24), Fix.june(10, 11, 25), Fix.june(10, 22), Fix.june(11, 0)]
        #expect(dates(now, logs: [Fix.log(now)]) == expected.sorted())
    }

    @Test func muteEndIsExact() {
        let now = Fix.june(10, 8, 0, second: 30)
        let muted = Fix.june(10, 10, 0, second: 15)
        var expected = [now] + ticks(from: now, count: 27)
        expected += [muted, Fix.june(10, 22), Fix.june(11, 0)]
        #expect(dates(now, mutedUntil: muted) == expected.sorted())
    }

    @Test func muteToTheCutoffIsListedOnce() {
        let now = Fix.june(10, 21)
        let result = dates(now, mutedUntil: Fix.june(10, 22))
        #expect(result == [now, Fix.june(10, 21, 30), Fix.june(10, 22), Fix.june(11, 0)])
    }

    @Test func goalMetNeedsOnlyRollover() {
        let now = Fix.june(10, 9)
        #expect(dates(now, logs: [Fix.log(now, 5)]) == [now, Fix.june(11, 0)])
    }

    @Test func quietWindowNeedsOnlyRollover() {
        let now = Fix.june(10, 22, 30)
        #expect(dates(now) == [now, Fix.june(11, 0)])
    }

    @Test func nothingFollowsAPassedRollover() {
        let now = Fix.june(11, 0)
        #expect(dates(now) == [now])
    }

    @Test(arguments: [
        Fix.schedule(),
        Fix.schedule(wake: 540, sleep: 60),
        Fix.schedule(wake: 600, sleep: 180, buffer: 30),
        Fix.schedule(wake: 1320, sleep: 840, buffer: 180)
    ])
    func statusNeverChangesBetweenDates(schedule: Schedule) {
        let window = Fix.window(day: 10, schedule: schedule)
        let wake = window.wake
        func after(_ minutes: Double) -> Date { wake.addingTimeInterval(minutes * 60) }
        let patterns: [[LogEntry]] = [
            [],
            [Fix.log(wake)],
            [Fix.log(wake, 0.5), Fix.log(after(90), 2)],
            [Fix.log(wake, 3.5)],
            [Fix.log(wake, 8)]
        ]
        let mutes: [Date?] = [nil, after(100.25), after(400), window.cutoffStart]
        let starts = [window.start, after(-10.5), after(95.75), window.cutoffStart.addingTimeInterval(-90)]
        for bottles in [2, 4.5, 7] {
            for logs in patterns {
                for muted in mutes {
                    for now in starts {
                        check(window: window, target: Fix.target(bottles), logs: logs, muted: muted, now: now)
                    }
                }
            }
        }
    }

    private func check(window: DayWindow, target: Target, logs: [LogEntry], muted: Date?, now: Date) {
        func status(_ date: Date) -> PaceStatus {
            HydrationEngine.pace(logs: logs, target: target, window: window, mutedUntil: muted, now: date).status
        }
        let result = WidgetTimeline.dates(now: now, window: window, target: target, logs: logs, mutedUntil: muted)
        #expect(result.first == now)
        #expect(result.last == window.end)
        #expect(zip(result, result.dropFirst()).allSatisfy { $0 < $1 })

        let shown = result.map { status($0) }
        var index = 0
        var minute = Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate / 60).rounded(.up) * 60)
        var stale: [Date] = []
        while minute < window.end {
            while index + 1 < result.count && result[index + 1] <= minute {
                index += 1
            }
            if status(minute) != shown[index] {
                stale.append(minute)
            }
            minute = minute.addingTimeInterval(60)
        }
        #expect(stale.isEmpty)
    }
}
