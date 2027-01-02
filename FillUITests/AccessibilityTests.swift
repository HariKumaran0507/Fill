import XCTest

final class AccessibilityTests: FlowTestCase {
    private static let largestText = [
        "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
    ]

    @MainActor
    func testLargestTextSizeCanStillLog() {
        let app = launch(extra: Self.largestText)
        assertExists("today.fraction", in: app)
        keepScreenshot("Largest text Today", of: app)
        tap("today.addFull", in: app)
        scrollTo("today.fraction", in: app)
        assertToday("1 / 4.5", "24 / 108 oz", in: app)
        keepScreenshot("Largest text after log", of: app)
    }

    @MainActor
    func testDarkMode() throws {
        let app = launch(at: "12:00", logs: [30], extra: ["-uiTestDark"])
        assertToday("1 / 4.5", "24 / 108 oz", in: app)
        XCTAssertLessThan(try brightness(of: app), 0.4, "The screen is not dark")
        try audit(app, named: "Audit Dark Today")
        app.tabBars.buttons["Week"].tap()
        assertExists("week.average", in: app)
        try audit(app, named: "Audit Dark Week")
        app.tabBars.buttons["Shortcuts"].tap()
        assertExists("surfaces.widgets", in: app)
        try audit(app, named: "Audit Dark Shortcuts")
    }

    @MainActor
    func testDarkProfile() throws {
        let app = launch(extra: ["-uiTestDark"])
        tap("today.profile", in: app)
        assertExists("profile.done", in: app)
        try audit(app, named: "Audit Dark Profile")
    }

    @MainActor
    func testLargestTextWeekIsAList() {
        let app = launch(at: "15:00", logs: [10, 1450], extra: Self.largestText)
        app.tabBars.buttons["Week"].tap()
        scrollTo("week.day.2026-03-10", in: app)
        keepScreenshot("Largest text Week", of: app)
    }

    @MainActor
    func testNudgeTimesAndAlarmAtTheLargestTextAndInTheDark() {
        for (name, extra) in [("Largest text", Self.largestText), ("Dark", ["-uiTestDark"])] {
            let app = launch(at: "12:00", extra: extra + ["-uiTestNotifications", "allowed"])
            scrollTo("today.laterNudges", in: app)
            keepScreenshot("\(name) nudge times", of: app)
            tap("today.profile", in: app)
            scrollTo("profile.alarm", in: app)
            keepScreenshot("\(name) alarm", of: app)
        }
    }

    /// Mean of the screen, 0 for black and 1 for white.
    @MainActor
    private func brightness(of app: XCUIApplication) throws -> Double {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Double(try XCTUnwrap(context.data).load(as: UInt8.self)) / 255
    }

    /// Measures the growth itself: Apple's audit of this long page is unreliable on some sizes.
    @MainActor
    func testProfileTextGrows() {
        func height(_ extra: [String]) -> CGFloat {
            let app = launch(extra: extra)
            tap("today.profile", in: app)
            let title = app.staticTexts["Wake time"].firstMatch
            XCTAssertTrue(title.waitForExistence(timeout: Self.timeout))
            keepScreenshot(extra.isEmpty ? "Profile normal text" : "Largest text Profile", of: app)
            return title.frame.height
        }
        XCTAssertGreaterThan(height(Self.largestText), height([]) * 1.8)
    }

    @MainActor
    func testAuditSetup() throws {
        let app = launch(onboarded: false)
        assertExists("setup.continue", in: app)
        try audit(app, named: "Audit Setup")
        tap("setup.continue", in: app)
        assertExists("setup.enableNudges", in: app)
        try audit(app, named: "Audit Setup Nudges")
    }

    @MainActor
    func testAuditToday() throws {
        let app = launch(at: "12:00", logs: [30])
        assertExists("today.fraction", in: app)
        try audit(app, named: "Audit Today")
    }

    @MainActor
    func testAuditProfile() throws {
        let app = launch()
        tap("today.profile", in: app)
        assertExists("profile.done", in: app)
        try audit(app, named: "Audit Profile")
    }
}
