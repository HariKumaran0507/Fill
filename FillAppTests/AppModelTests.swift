import Foundation
import Testing
import UserNotifications
@testable import Fill

@MainActor struct AppModelTests {
    private let center = FakeCenter()

    private func makeModel(storeFails: Bool = false) -> AppModel {
        var options = LaunchOptions()
        options.now = Date(timeIntervalSince1970: 1_781_524_800) // 2026-06-15 12:00 UTC
        options.timeZone = TimeZone(identifier: "UTC")
        options.inMemory = true
        options.onboarded = true
        options.storeFails = storeFails
        return AppModel(options: options, center: center, activities: FakeActivityClient())
    }

    @Test func logActionStartsStoreLogsAndReschedules() async {
        let model = makeModel()
        await model.handleAction("LOG_FULL")
        #expect(model.phase == .ready)
        #expect(model.today?.drinks.map(\.source) == [.notification])
        #expect(!center.pending.isEmpty)
        #expect(center.deliveredClears == 1)
    }

    @Test func muteActionMutes() async {
        let model = makeModel()
        await model.handleAction("MUTE_2H")
        #expect(model.today?.mutedUntil != nil)
        #expect(model.today?.drinks.isEmpty == true)
        #expect(center.deliveredClears == 0)
    }

    @Test func otherActionsDoNothing() async {
        let model = makeModel()
        model.start()
        await model.handleAction("com.apple.UNNotificationDefaultActionIdentifier")
        #expect(model.today?.drinks.isEmpty == true)
        #expect(model.today?.mutedUntil == nil)
        #expect(center.pending.isEmpty)
    }

    @Test func tappingTheNotificationOpensToday() async {
        let model = makeModel()
        model.start()
        model.tab = .week
        await model.handleAction(UNNotificationDefaultActionIdentifier)
        #expect(model.tab == .today)
        #expect(model.today?.drinks.isEmpty == true)
    }

    @Test func onlyLogsClearDelivered() {
        let model = makeModel()
        model.start()
        model.log(.full)
        #expect(center.deliveredClears == 1)
        model.undoLast()
        #expect(center.deliveredClears == 1)
        #expect(model.today?.drinks.isEmpty == true)
    }

    @Test func failedStoreCanBeRetried() {
        let model = makeModel(storeFails: true)
        model.start()
        #expect(model.phase == .failed)
        model.options.storeFails = false
        model.retry()
        #expect(model.phase == .ready)
        #expect(model.today != nil)
    }

    @Test func foregroundRetriesAFailedStore() async {
        let model = makeModel(storeFails: true)
        model.start()
        model.options.storeFails = false
        await model.refresh()
        #expect(model.phase == .ready)
        model.stopRefreshing()
    }

    @Test func invalidSaveKeepsOldProfile() {
        let model = makeModel()
        model.start()
        var draft = model.profile
        draft.weightLbs = 10
        #expect(!model.save(draft))
        #expect(model.errorMessage != nil)
        #expect(model.profile.weightLbs == 180)
    }

    @Test func deniedPermissionIsReported() async {
        center.status = .denied
        let model = makeModel()
        model.start()
        await model.refresh()
        #expect(model.notifications == .denied)
        #expect(center.pending.isEmpty)
        model.stopRefreshing()
    }

    @Test func skippedPermissionCanBeGrantedLater() async {
        center.status = .notDetermined
        let model = makeModel()
        model.start()
        await model.refresh()
        #expect(model.notifications == .notAsked)
        #expect(center.pending.isEmpty)
        center.status = .authorized
        #expect(await model.requestNotifications())
        #expect(model.notifications == .allowed)
        #expect(!center.pending.isEmpty)
        model.stopRefreshing()
    }
}
