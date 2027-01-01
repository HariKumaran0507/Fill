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
    }

    /// Mean of the screen, 0 for black and 1 for white.
    @MainActor
    private func brightness(of app: XCUIApplication) throws -> Double {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        var pixel: UInt8 = 0
        let context = try XCTUnwrap(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Double(try XCTUnwrap(context.data).load(as: UInt8.self)) / 255
    }

    @MainActor
    func testAuditSetup() throws {
        let app = launch(onboarded: false)
        assertExists("setup.continue", in: app)
        try audit(app, named: "Audit Setup")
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
