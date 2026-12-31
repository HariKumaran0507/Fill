import XCTest

final class ProfileFlowTests: FlowTestCase {
    /// 48 oz logged stays 48 oz; the target becomes 3.5 bottles of 32 oz.
    @MainActor
    func testChangingBottleSizeKeepsOunces() {
        let app = launch(at: "12:00", logs: [30, 90])
        assertToday("2 / 4.5", "48 / 108 oz", in: app)
        tap("today.profile", in: app)
        tap("profile.bottle.32", in: app)
        keepScreenshot("FLO-7 Profile with 32 oz", of: app)
        tap("profile.done", in: app)
        assertToday("1.5 / 3.5", "48 / 112 oz", in: app)
        keepScreenshot("FLO-7 Today with 32 oz", of: app)
    }

    /// 24 oz is 710 mL and the 108 oz target is 3194 mL.
    @MainActor
    func testMetricUnitsShowMilliliters() {
        let app = launch()
        tap("today.profile", in: app)
        // A tap in the middle of the row misses the switch.
        scrollTo("profile.metric", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        keepScreenshot("Profile metric", of: app)
        tap("profile.done", in: app)
        assertToday("0 / 4.5", "0 / 3194 milliliters", in: app)
        tap("today.addFull", in: app)
        assertToday("1 / 4.5", "710 / 3194 milliliters", in: app)
        keepScreenshot("Today metric", of: app)
    }

    /// A 20 oz bottle makes the target 5.5 bottles, 110 oz.
    @MainActor
    func testCustomBottleSize() {
        let app = launch()
        tap("today.profile", in: app)
        tap("profile.bottle.custom", in: app)
        replaceText("profile.bottle.field", with: "20", in: app)
        keepScreenshot("Profile custom bottle", of: app)
        tap("profile.done", in: app)
        tap("today.addFull", in: app)
        assertToday("1 / 5.5", "20 / 110 oz", in: app)
    }

    @MainActor
    func testTooSmallCustomBottleIsRejected() {
        let app = launch()
        tap("today.profile", in: app)
        tap("profile.bottle.custom", in: app)
        replaceText("profile.bottle.field", with: "5", in: app)
        let message = app.staticTexts["Choose a bottle from 8 to 128 oz."]
        XCTAssertTrue(message.waitForExistence(timeout: Self.timeout))
        keepScreenshot("Profile 5 oz rejected", of: app)
        // Asks for the button itself, in case the toolbar's container carries the same identifier.
        wait(for: app.navigationBars.buttons["profile.done"], toMatch: NSPredicate(format: "enabled == false"))
    }

    @MainActor
    func testCancelDiscardsChanges() {
        let app = launch()
        tap("today.profile", in: app)
        tap("profile.bottle.32", in: app)
        tap("profile.cancel", in: app)
        assertGone("profile.cancel", in: app)
        assertToday("0 / 4.5", "0 / 108 oz", in: app)
        keepScreenshot("Profile cancelled", of: app)
    }

    @MainActor
    func testTargetStepperAndUseCalculated() {
        let app = launch()
        tap("today.profile", in: app)
        scrollTo("profile.target", in: app)
        let increment = NSPredicate(format: "label ENDSWITH 'Increment' OR identifier ENDSWITH 'Increment'")
        app.buttons.matching(increment).firstMatch.tap()
        keepScreenshot("Profile manual target", of: app)
        tap("profile.done", in: app)
        assertToday("0 / 5", "0 / 120 oz", in: app)
        keepScreenshot("Today manual target", of: app)

        tap("today.profile", in: app)
        tap("profile.useCalculated", in: app)
        tap("profile.done", in: app)
        assertToday("0 / 4.5", "0 / 108 oz", in: app)
        keepScreenshot("Today calculated target restored", of: app)
    }

    /// The switch is not tapped: the Health permission sheet cannot be driven here.
    @MainActor
    func testHealthSectionIsReachable() {
        let app = launch()
        tap("today.profile", in: app)
        scrollTo("profile.health.description", in: app)
        assertExists("profile.health", in: app)
        assertLabel(
            "profile.health.description",
            "Saves the water you log to Apple Health. Fill never counts water from other apps.",
            in: app
        )
        keepScreenshot("HLT-1 Profile Health section", of: app)
    }

    /// 400 lb gives 9.5 bottles, 228 oz, above the 200 oz caution line.
    @MainActor
    func testCautionAtHighTarget() {
        let app = launch()
        tap("today.profile", in: app)
        scrollTo("profile.target", in: app)
        XCTAssertFalse(element("profile.caution", in: app).exists)
        replaceText("profile.weight", with: "400", in: app)
        app.toolbars.buttons["Done"].tap()
        scrollTo("profile.caution", in: app)
        keepScreenshot("Profile high target caution", of: app)
    }
}
