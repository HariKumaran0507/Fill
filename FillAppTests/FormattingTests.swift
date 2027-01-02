import FillCore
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

@Test func laterNudgesAreTimesOnlyAndHiddenWhenSilent() {
    let times = [noon.addingTimeInterval(1800), noon.addingTimeInterval(3000)]
    func later(_ status: PaceStatus, _ dates: [Date], notificationsOff: Bool = false) -> String? {
        PaceCopy(
            status: status,
            delta: 0,
            nextNudge: noon,
            laterNudges: dates,
            mutedUntil: nil,
            cutoff: noon.addingTimeInterval(3600),
            notificationsOff: notificationsOff
        ).later
    }
    #expect(later(.onPace, times) == "Then \(Format.time(times[0])), \(Format.time(times[1]))")
    #expect(later(.onPace, []) == nil)
    #expect(later(.onPace, times, notificationsOff: true) == nil)
    for status in [PaceStatus.goalMet, .muted, .quietWindow] {
        #expect(later(status, times) == nil)
    }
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

@Test func amountsFollowTheUnits() {
    #expect(Format.amount(24, metric: false) == "24 oz")
    #expect(Format.amount(24, metric: true) == "710 mL")
    #expect(Format.amount(12, metric: true, spoken: true) == "355 milliliters")
    #expect(Format.amount(8, metric: false, spoken: true) == "8 ounces")
    #expect(Format.drink(bottles: 1, ounces: 24, metric: true) == "+1 btl (710 mL)")
    #expect(Format.weightField(180, metric: false) == "180")
    #expect(Format.weightField(180, metric: true) == "81.6")
    #expect(Format.volumeField(12.5, metric: false) == "12.5")
    #expect(Format.volumeField(24, metric: true) == "710")
}

@Test(arguments: [false, true])
func untouchedFieldsNeverDrift(metric: Bool) {
    for value in [8.0, 24, 33.3, 128] {
        let text = Format.volumeField(value, metric: metric)
        #expect(Format.storedOunces(text, keeping: value, metric: metric) == value)
    }
    for pounds in [80.0, 180, 180.25, 400] {
        let text = Format.weightField(pounds, metric: metric)
        #expect(Format.storedPounds(text, keeping: pounds, metric: metric) == pounds)
    }
}

@Test func editedFieldsConvertBack() {
    #expect(Format.storedPounds("100", keeping: 180, metric: true) == Units.pounds(fromKilograms: 100))
    #expect(Format.storedPounds("81,5", keeping: 180, metric: false) == 81.5)
    #expect(Format.storedPounds("", keeping: 180, metric: true) == 0)
    #expect(Format.storedOunces("500", keeping: 24, metric: true) == Units.ounces(fromMilliliters: 500))
    #expect(Format.storedOunces("nan", keeping: 24, metric: false) == 0)
}

@Test func limitsRoundInward() {
    #expect(Format.weightLimits(80...400, metric: false) == "80 to 400")
    #expect(Format.weightLimits(80...400, metric: true) == "36.3 to 181.4")
    #expect(Format.volumeLimits(8...128, metric: false) == "8 to 128")
    #expect(Format.volumeLimits(8...128, metric: true) == "237 to 3785")
    #expect(Format.volumeLimits(1...128, metric: true) == "30 to 3785")
}

@MainActor private func rejected(_ weight: String, _ bottle: String, metric: Bool) -> [String] {
    var draft = ProfileDraft()
    draft.usesMetric = metric
    draft.weightLbs = Format.storedPounds(weight, keeping: draft.weightLbs, metric: metric)
    draft.bottleOz = Format.storedOunces(bottle, keeping: draft.bottleOz, metric: metric)
    return HydrationStore.validate(draft).compactMap { error -> String? in
        if case .invalid(let field, _) = error { return field }
        return nil
    }
}

@MainActor @Test func bothEndsOfTheLimitsPassInBothUnits() {
    #expect(rejected("80", "8", metric: false).isEmpty)
    #expect(rejected("400", "128", metric: false).isEmpty)
    #expect(rejected("79.9", "7.9", metric: false) == ["weight", "bottle"])
    #expect(rejected("400.1", "128.1", metric: false) == ["weight", "bottle"])
    #expect(rejected("36.3", "237", metric: true).isEmpty)
    #expect(rejected("181.4", "3785", metric: true).isEmpty)
    #expect(rejected("36.2", "236", metric: true) == ["weight", "bottle"])
    #expect(rejected("181.5", "3786", metric: true) == ["weight", "bottle"])
}

@Test func customDrinkLimitsPassInMilliliters() throws {
    for text in ["30", "3785"] {
        let ounces = try #require(Format.typedOunces(text, metric: true))
        #expect((1...128).contains(ounces))
    }
}

@MainActor @Test func errorsNameLimitsInTheChosenUnits() {
    var draft = ProfileDraft()
    draft.usesMetric = true
    draft.weightLbs = 0
    draft.bottleOz = 0
    #expect(HydrationStore.validate(draft) == [
        .invalid(field: "weight", reason: "Enter a weight from 36.3 to 181.4 kg."),
        .invalid(field: "bottle", reason: "Choose a bottle from 237 to 3785 mL.")
    ])
}
