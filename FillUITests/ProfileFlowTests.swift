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
