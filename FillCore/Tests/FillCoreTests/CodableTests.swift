import FillCore
import Foundation
import Testing

// These types are not stubbed, so these tests pass already.
struct CodableTests {
    @Test func dayKeyIsAPlainString() throws {
        let data = try JSONEncoder().encode(Fix.key("2026-06-15"))
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text == "\"2026-06-15\"")
        #expect(try JSONDecoder().decode(DayKey.self, from: data) == Fix.key("2026-06-15"))
    }

    @Test func plannedNudgeRoundTrips() throws {
        let nudge = PlannedNudge(fireDate: Fix.june(15, 8, 38), ordinal: .followUp, isAnchor: false)
        let data = try JSONEncoder().encode(nudge)
        #expect(try JSONDecoder().decode(PlannedNudge.self, from: data) == nudge)
    }
}
