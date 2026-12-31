import Foundation
import Testing
@testable import Fill

@MainActor private final class Reloads {
    var count = 0
}

@MainActor struct IntentLoggingTests {
    private let center = FakeCenter()
    private let reloads = Reloads()

    private func makeModel(storeFails: Bool = false, onboarded: Bool = true) -> AppModel {
        var options = LaunchOptions()
        options.now = Date(timeIntervalSince1970: 1_781_524_800) // 2026-06-15 12:00 UTC
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = onboarded
        options.storeFails = storeFails
        let reloads = self.reloads
        return AppModel(
            options: options,
            center: center,
            reloadWidgets: { reloads.count += 1 },
            activities: FakeActivityClient()
        )
    }

    @Test func logsWithItsSourceThenDebouncesThenUndoes() async throws {
        let model = makeModel()
        try await model.logFromIntent(.full, source: .nfc)
        #expect(model.today?.drinks.map(\.source) == [.nfc])
        #expect(model.week?.days.last?.bottles == 1)
        #expect(!center.pending.isEmpty)
        #expect(reloads.count == 1)

        try await model.logFromIntent(.full, source: .widget)
        #expect(model.today?.drinks.count == 1)
        #expect(reloads.count == 1)

        let id = try #require(model.today?.drinks.first?.id)
        try await model.undoFromIntent(logID: id)
        #expect(model.today?.drinks.isEmpty == true)
        #expect(model.week?.days.last?.bottles == 0)
        #expect(reloads.count == 2)
        try await model.undoFromIntent(logID: id)
        #expect(reloads.count == 2)
    }

    @Test func throwsWhenTheStoreIsUnavailable() async {
        let model = makeModel(storeFails: true)
        await #expect(throws: StoreError.unavailable) {
            try await model.logFromIntent(.full, source: .shortcut)
        }
        #expect(reloads.count == 0)
    }

    @Test func throwsBeforeSetup() async {
        let model = makeModel(onboarded: false)
        await #expect(throws: StoreError.unavailable) {
            try await model.logFromIntent(.half, source: .shortcut)
        }
        #expect(reloads.count == 0)
    }
}
