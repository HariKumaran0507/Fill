import FillCore
import Testing

struct TargetTests {
    private func target(
        _ profile: Profile = Fix.profile(),
        _ modifiers: DayModifiers = DayModifiers(),
        day: String = "2026-06-15"
    ) -> Target {
        HydrationEngine.target(profile: profile, modifiers: modifiers, dayKey: Fix.key(day))
    }

    @Test func referenceTargets() {
        let base = target()
        #expect(base.rawOz == 107)
        #expect(base.bottles == 4.5)
        #expect(base.bottleOz == 24)
        let workout = target(Fix.profile(), DayModifiers(workout: true))
        #expect(workout.rawOz == 131)
        #expect(workout.bottles == 5.5)
        let plain = target(Fix.profile(creatine: false))
        #expect(plain.rawOz == 95)
        #expect(plain.bottles == 4.0)
    }

    @Test func largerBottle() {
        let result = target(Fix.profile(bottle: 32))
        #expect(result.bottles == 3.5)
        #expect(result.bottleOz == 32)
    }

    @Test func neverBelowTwoBottles() {
        let result = target(Fix.profile(weight: 80, bottle: 40, creatine: false))
        #expect(result.rawOz == 42)
        #expect(result.bottles == 2)
    }

    @Test func proteinAddsEight() {
        let result = target(Fix.profile(protein: true))
        #expect(result.rawOz == 115)
        #expect(result.bottles == 5.0)
    }

    @Test func eachModifierAddsUnroundedBottleShare() {
        let heat = target(Fix.profile(), DayModifiers(heat: true))
        #expect(heat.rawOz == 119)
        #expect(heat.bottles == 5.0)
        let alcohol = target(Fix.profile(), DayModifiers(alcoholLastNight: true))
        #expect(alcohol.rawOz == 125)
        #expect(alcohol.bottles == 5.0)
        let drinking = target(Fix.profile(), DayModifiers(drinkingToday: true))
        #expect(drinking.rawOz == 119)
        #expect(drinking.bottles == 5.0)
        let all = target(
            Fix.profile(),
            DayModifiers(workout: true, heat: true, alcoholLastNight: true, drinkingToday: true)
        )
        #expect(all.rawOz == 173)
        #expect(all.bottles == 7.0)
    }

    @Test func electrolytesAddNothing() {
        let result = target(Fix.profile(), DayModifiers(electrolytes: true))
        #expect(result.rawOz == 107)
        #expect(result.bottles == 4.5)
    }

    @Test func loadingCoversFirstThroughSeventhDay() {
        let days = Fix.key("2026-06-10")...Fix.key("2026-06-16")
        let profile = Fix.profile(loading: days)
        #expect(target(profile, day: "2026-06-10").rawOz == 131)
        #expect(target(profile, day: "2026-06-16").rawOz == 131)
        #expect(target(profile, day: "2026-06-16").bottles == 5.5)
        #expect(target(profile, day: "2026-06-17").rawOz == 107)
    }

    @Test func overrideReplacesBaselineOnly() {
        let profile = Fix.profile(override: 100, protein: true)
        let result = target(profile)
        #expect(result.rawOz == 100)
        #expect(result.bottles == 4.0)
        let workout = target(profile, DayModifiers(workout: true))
        #expect(workout.rawOz == 124)
        #expect(workout.bottles == 5.0)
    }
}
