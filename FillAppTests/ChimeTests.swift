import FillCore
import Foundation
import Testing
@testable import Fill

@MainActor struct ChimeTests {
    @Test(arguments: [
        (NudgeIntensity.gentle, PlannedNudge.Ordinal.first, "nudge-soft.caf"),
        (.gentle, .followUp, "nudge-soft.caf"),
        (.standard, .first, "nudge-soft.caf"),
        (.standard, .followUp, "nudge-firm.caf")
    ])
    func soundFollowsOrdinalAndIntensity(intensity: NudgeIntensity, ordinal: PlannedNudge.Ordinal, name: String) {
        #expect(NotificationScheduler.soundName(for: ordinal, intensity: intensity) == name)
    }

    @Test(arguments: ["nudge-soft", "nudge-firm", "nudge-silent"])
    func chimeIsBundled(name: String) {
        #expect(Bundle.main.url(forResource: name, withExtension: "caf") != nil)
    }
}
