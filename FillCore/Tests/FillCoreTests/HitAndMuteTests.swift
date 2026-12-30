import FillCore
import Foundation
import Testing

struct HitAndMuteTests {
    private func isHit(_ loggedOz: Double) -> Bool {
        HydrationEngine.isHit(loggedOz: loggedOz, targetOz: 132, bottleOz: 24)
    }

    @Test func hitAllowsHalfABottleShort() {
        #expect(isHit(120))
        #expect(isHit(120 - 0.000_000_001))
        #expect(isHit(132))
    }

    // Also passes against the stub.
    @Test func moreThanHalfABottleShortMisses() {
        #expect(!isHit(119))
        #expect(!isHit(108))
    }

    private func muteEnd(_ hour: Int, _ minute: Int = 0) -> Date? {
        HydrationEngine.muteEnd(now: Fix.june(15, hour, minute), window: Fix.window(day: 15))
    }

    @Test func muteLastsTwoHours() {
        #expect(muteEnd(14) == Fix.june(15, 16))
    }

    @Test func muteStopsAtCutoff() {
        #expect(muteEnd(21) == Fix.june(15, 22))
    }

    // Also passes against the stub.
    @Test func muteDoesNothingInQuietWindow() {
        #expect(muteEnd(22) == nil)
        #expect(muteEnd(22, 5) == nil)
    }
}
