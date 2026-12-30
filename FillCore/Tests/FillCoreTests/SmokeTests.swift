import FillCore
import Testing

@Test func dayKeysOrderByDate() {
    #expect(DayKey(rawValue: "2026-12-31") < DayKey(rawValue: "2027-01-01"))
}
