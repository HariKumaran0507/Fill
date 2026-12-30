import XCTest

final class SetupFlowTests: FlowTestCase {
    @MainActor
    func testFirstRunSetupThenFirstLog() {
        let app = launch(onboarded: false)
        tap("setup.continue", in: app)
        tap("setup.skipNudges", in: app)
        assertToday("0 / 4.5", "0 / 108 oz", in: app)
        assertExists("today.feed.empty", in: app)
        keepScreenshot("FLO-1 empty Today after setup", of: app)

        tap("today.addFull", in: app)
        assertToday("1 / 4.5", "24 / 108 oz", in: app)
        assertGone("today.feed.empty", in: app)
        keepScreenshot("FLO-1 first log", of: app)
    }

    @MainActor
    func testInvalidWeightBlocksSetup() {
        let app = launch(onboarded: false)
        replaceText("profile.weight", with: "10", in: app)
        assertEnabled("setup.continue", false, in: app)
        let range = NSPredicate(format: "label CONTAINS '80' AND label CONTAINS '400'")
        XCTAssertTrue(app.staticTexts.matching(range).firstMatch.waitForExistence(timeout: Self.timeout))
        keepScreenshot("Setup invalid weight", of: app)
    }

    @MainActor
    func testStoreFailureShowsRetry() {
        let app = launch(storeFails: true)
        assertExists("storeError.retry", in: app)
        tap("storeError.retry", in: app)
        assertExists("storeError.retry", in: app)
        assertGone("today.addFull", in: app)
        keepScreenshot("APP-2 store failure", of: app)
    }
}
