import Foundation
import Testing
@testable import Fill

@Test(arguments: [(2.0, "2"), (4.5, "4.5"), (0.9, "0.9"), (0.75, "0.8"), (1.96, "2"), (0, "0")])
func numbersShowAtMostOneDecimal(value: Double, text: String) {
    #expect(Format.number(value) == text)
}

@Test func ouncesAreRounded() {
    #expect(Format.ounces(47.6) == "48")
    #expect(Format.drink(bottles: 1, ounces: 24) == "+1 btl (24 oz)")
}

private let noon = Date(timeIntervalSinceReferenceDate: 43_200)

private func copy(
    nextNudge: Date? = noon,
    mutedUntil: Date? = nil,
    denied: Bool = false,
    delta: Double = -0.9,
    muted: Bool = false
) -> PaceCopy {
    PaceCopy(
        status: muted ? .muted : .behindPace,
        delta: delta,
        nextNudge: nextNudge,
        mutedUntil: mutedUntil,
        cutoff: noon.addingTimeInterval(3600),
        notificationsOff: denied
    )
}

@Test func paceCopyNamesTheGapAndNextNudge() {
    #expect(copy().title == "Behind pace (0.9 btl)")
    #expect(copy().subtitle == "Next nudge around \(Format.time(noon))")
    #expect(copy(nextNudge: nil).subtitle == "No more nudges today")
    #expect(copy(nextNudge: noon.addingTimeInterval(86_400)).subtitle == "No more nudges today")
}

@Test func paceCopyNeverPromisesANudgeWhenNotificationsAreOff() {
    #expect(copy(denied: true).subtitle == "Notifications are off")
    #expect(copy(mutedUntil: noon, denied: true, muted: true).subtitle == "Notifications are off")
}

@Test func muteShowsWhenNudgesResume() {
    #expect(copy(mutedUntil: noon, muted: true).subtitle == "Nudges resume at \(Format.time(noon))")
    let cutoff = noon.addingTimeInterval(3600)
    #expect(copy(mutedUntil: cutoff, muted: true).subtitle == "No more nudges today")
}
