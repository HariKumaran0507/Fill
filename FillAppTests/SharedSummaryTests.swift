import FillCore
import Foundation
import Security
import Testing
@testable import Fill

@MainActor struct SharedSummaryTests {
    private let start = Date(timeIntervalSince1970: 1_781_524_800)

    private func state(_ hours: Double, logged: Double = 1) -> WidgetState {
        WidgetState(
            date: start.addingTimeInterval(hours * 3600),
            loggedBottles: logged,
            targetBottles: 4.5,
            bottleOz: 24,
            status: .onPace,
            fraction: logged / 4.5
        )
    }

    @Test func savesReplacesAndRemoves() {
        let service = "test.\(UUID().uuidString)"
        // No group: the simulator has no provisioning profile to name one.
        func save(_ entries: [WidgetState]?) -> OSStatus {
            SharedSummary.save(entries, service: service, groups: [nil])
        }
        #expect(SharedSummary.load(service: service) == nil)
        #expect(save([state(0)]) == errSecSuccess)
        #expect(SharedSummary.load(service: service) == [state(0)])
        #expect(save([state(0, logged: 2), state(1)]) == errSecSuccess)
        #expect(SharedSummary.load(service: service) == [state(0, logged: 2), state(1)])
        #expect(save(nil) == errSecSuccess)
        #expect(SharedSummary.load(service: service) == nil)
        #expect(save(nil) == errSecSuccess)
    }

    @Test func reportsAnInstallWithoutAUsableGroup() {
        let status = SharedSummary.save([state(0)], service: "test.\(UUID().uuidString)", groups: [])
        #expect(status == errSecMissingEntitlement)
    }

    @Test func showsTheStateInForceUntilTheSummaryEnds() throws {
        let entries = [state(0), state(1), state(2), state(3)]
        let middle = try #require(SharedSummary.current(entries, at: start.addingTimeInterval(5400)))
        #expect(middle.states == [state(1), state(2)])
        #expect(middle.end == state(3).date)
        #expect(SharedSummary.current(entries, at: start.addingTimeInterval(-60))?.states.first == state(0))
        #expect(SharedSummary.current(entries, at: state(3).date) == nil)
        #expect(SharedSummary.current([], at: start) == nil)
    }
}

@MainActor private final class Shared {
    var summaries: [[WidgetState]?] = []
    var status = errSecSuccess
}

@MainActor struct SummarySharingTests {
    private let shared = Shared()

    private func makeModel(onboarded: Bool = true) -> AppModel {
        var options = LaunchOptions()
        options.now = Date(timeIntervalSince1970: 1_781_524_800) // 2026-06-15 12:00 UTC
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = onboarded
        let shared = self.shared
        return AppModel(
            options: options,
            center: FakeCenter(),
            reloadWidgets: {},
            shareSummary: {
                shared.summaries.append($0)
                return shared.status
            },
            activities: FakeActivityClient()
        )
    }

    @Test func everyLogIsSharedAndAFailureIsShown() throws {
        let model = makeModel()
        model.start()
        model.log(.full)
        let latest = try #require(shared.summaries.last)
        let entries = try #require(latest)
        #expect(entries.first?.loggedBottles == 1)
        #expect(model.widgetFailure == nil)

        shared.status = errSecMissingEntitlement
        model.undoLast()
        #expect(model.widgetFailure == errSecMissingEntitlement)
    }

    @Test func aNewInstallClearsAnOldSummary() async {
        let model = makeModel(onboarded: false)
        await model.refresh()
        #expect(shared.summaries == [nil])
    }
}
