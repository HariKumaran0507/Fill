import XCTest

final class TabFlowTests: FlowTestCase {
    @MainActor
    func testThreeTabsOpen() {
        let app = launch()
        openTab("Shortcuts", in: app)
        assertExists("surfaces.widgets", in: app)
        openTab("Week", in: app)
        assertExists("week.empty", in: app)
        openTab("Today", in: app)
        assertExists("today.fraction", in: app)
    }

    /// 72 oz is under the 96 oz needed to hit a 108 oz target.
    @MainActor
    func testWeekAfterThreeLogs() {
        let app = launch(at: "12:00", logs: [10, 20, 30])
        openTab("Week", in: app)
        assertLabel("week.average", "3 btl", in: app)
        assertLabel("week.hitRate", "0 / 1", in: app)
        keepScreenshot("Week missed day", of: app)
    }

    @MainActor
    func testWeekCountsAHit() {
        let app = launch(at: "15:00", logs: [10, 20, 30, 40, 50])
        openTab("Week", in: app)
        assertLabel("week.hitRate", "1 / 1", in: app)
        keepScreenshot("Week hit day", of: app)
    }

    @MainActor
    func testWeekEmptyState() {
        let app = launch()
        openTab("Week", in: app)
        assertExists("week.empty", in: app)
        XCTAssertFalse(element("week.average", in: app).exists)
        keepScreenshot("Week empty", of: app)
    }

    @MainActor
    func testNFCStepsShowMetalWarning() {
        let app = launch()
        openTab("Shortcuts", in: app)
        tap("surfaces.nfc.steps.Set up an NFC sticker", in: app)
        scrollTo("surfaces.nfc.warning", in: app)
        keepScreenshot("NFC steps", of: app)
    }

    @MainActor
    func testAuditShortcuts() throws {
        let app = launch()
        openTab("Shortcuts", in: app)
        assertExists("surfaces.widgets", in: app)
        try auditTab(app, named: "Audit Shortcuts")
    }

    @MainActor
    func testAuditWeek() throws {
        let app = launch(at: "12:00", logs: [10, 20, 30])
        openTab("Week", in: app)
        assertExists("week.average", in: app)
        try auditTab(app, named: "Audit Week")
    }

    @MainActor
    private func openTab(_ name: String, in app: XCUIApplication) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: Self.timeout), "\(name) tab is missing")
        button.tap()
    }

    @MainActor
    private func auditTab(_ app: XCUIApplication, named name: String) throws {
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
