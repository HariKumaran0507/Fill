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
    func testDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = launch(at: "12:00", logs: [30])
        assertToday("1 / 4.5", "24 / 108 oz", in: app)
        keepScreenshot("Dark mode Today", of: app)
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

    @MainActor
    private func audit(_ app: XCUIApplication, named name: String) throws {
        keepScreenshot(name, of: app)
        // Report every issue, not only the first.
        continueAfterFailure = true
        // Every issue still fails; recording it here adds which element it is.
        try app.performAccessibilityAudit { issue in
            let label = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" } ?? "unknown"
            XCTFail("\(name): \(issue.compactDescription) | \(label)")
            return true
        }
    }
}
