import Foundation
import Testing
@testable import Fill

@MainActor
struct UnitsStoreTests {
    private func makeStore(locale: String = "en_US") throws -> HydrationStore {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let store = HydrationStore(
            container: try StoreContainer.make(inMemory: true),
            calendar: { utc },
            now: { Date(timeIntervalSince1970: 1_781_524_800) }
        )
        store.locale = Locale(identifier: locale)
        return store
    }

    @Test(arguments: [("en_US", false), ("de_DE", true), ("en_GB", true)])
    func newUsersDefaultByLocale(locale: String, metric: Bool) throws {
        #expect(try makeStore(locale: locale).profile().usesMetric == metric)
    }

    @Test func savedUnitsOutlastTheLocale() throws {
        let store = try makeStore(locale: "de_DE")
        var draft = try store.profile()
        draft.usesMetric = false
        try store.save(draft)
        #expect(try !store.profile().usesMetric)
    }

    @Test func customBottleIsSavedExactly() throws {
        let store = try makeStore()
        var draft = ProfileDraft()
        draft.bottleOz = 20
        try store.save(draft)
        #expect(try store.profile().bottleOz == 20)
        _ = try store.log(.full, source: .app)
        #expect(try store.today().pace.loggedOz == 20)
    }

    @Test func changingUnitsOrBottleKeepsLoggedOunces() throws {
        let store = try makeStore()
        var draft = ProfileDraft()
        try store.save(draft)
        _ = try store.log(.full, source: .app)
        draft.usesMetric = true
        try store.save(draft)
        #expect(try store.profile() == draft)
        #expect(try store.today().drinks.map(\.ounces) == [24])
        #expect(try store.replan().usesMetric)
        draft.bottleOz = Format.storedOunces("500", keeping: draft.bottleOz, metric: true)
        try store.save(draft)
        #expect(try store.today().pace.loggedOz == 24)
    }

    @Test func amountErrorUsesTheChosenUnits() throws {
        let store = try makeStore()
        var draft = ProfileDraft()
        draft.usesMetric = true
        try store.save(draft)
        let expected = StoreError.invalid(field: "amount", reason: "Enter an amount from 30 to 3785 mL.")
        #expect(throws: expected) { _ = try store.log(.ounces(129), source: .app) }
    }
}
