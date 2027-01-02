import XCTest

/// Shared launch, lookup, wait and screenshot helpers. Holds no tests.
/// Default profile: 180 lb, 24 oz, wake 7:30, sleep 23:30, so cutoff 22:00 and target 4.5 bottles / 108 oz.
class FlowTestCase: XCTestCase {
    static let timeout: TimeInterval = 10
    private static let pinned = ["today.addFull", "today.addHalf", "today.undo", "today.custom"]

    /// `time` is UTC "HH:mm" on a fixed day; `logs` are full bottles logged that many minutes earlier.
    @MainActor
    func launch(
        at time: String = "09:00",
        onboarded: Bool = true,
        logs: [Int] = [],
        storeFails: Bool = false,
        extra: [String] = []
    ) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        var arguments = ["-uiTestInMemory", "-uiTestTimeZone", "UTC", "-uiTestNow", "2026-03-10T\(time):00Z"]
        arguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if onboarded { arguments.append("-uiTestOnboarded") }
        if !logs.isEmpty { arguments += ["-uiTestLogs", logs.map { String($0) }.joined(separator: ",")] }
        if storeFails { arguments.append("-uiTestStoreFails") }
        app.launchArguments = arguments + extra
        app.launch()
        return app
    }

    @MainActor
    func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    func assertExists(
        _ identifier: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(
            element(identifier, in: app).waitForExistence(timeout: Self.timeout),
            "\(identifier) is missing", file: file, line: line
        )
    }

    @MainActor
    func assertGone(
        _ identifier: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(
            element(identifier, in: app).waitForNonExistence(timeout: Self.timeout),
            "\(identifier) is still shown", file: file, line: line
        )
    }

    @MainActor
    func wait(
        for target: XCUIElement,
        toMatch predicate: NSPredicate,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: target)
        let result = XCTWaiter.wait(for: [expectation], timeout: Self.timeout)
        let found = target.exists ? target.label : "no element"
        XCTAssertEqual(result, .completed, "\(predicate) not met; found: \(found)", file: file, line: line)
    }

    @MainActor
    func assertLabel(
        _ identifier: String,
        _ text: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let predicate = NSPredicate(format: "exists == true AND label == %@", text)
        wait(for: element(identifier, in: app), toMatch: predicate, file: file, line: line)
    }

    /// The fraction and ounces on Today's pace card.
    @MainActor
    func assertToday(
        _ fraction: String,
        _ ounces: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertLabel("today.fraction", fraction, in: app, file: file, line: line)
        assertLabel("today.ounces", ounces, in: app, file: file, line: line)
    }

    @MainActor
    func assertEnabled(
        _ identifier: String,
        _ isEnabled: Bool,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let predicate = NSPredicate(format: "exists == true AND enabled == %@", NSNumber(value: isEnabled))
        wait(for: element(identifier, in: app), toMatch: predicate, file: file, line: line)
    }

    /// Drags the page by its margin until the element can be tapped.
    @MainActor
    @discardableResult
    func scrollTo(
        _ identifier: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        let target = element(identifier, in: app)
        XCTAssertTrue(
            target.waitForExistence(timeout: Self.timeout), "\(identifier) is missing", file: file, line: line
        )
        let margin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
        for _ in 0..<30 {
            guard target.exists else { break }
            if target.isHittable && isSettled(target) && !isCovered(target, in: app) { return target }
            // Aim for the upper middle, clear of the title bar and the pinned buttons.
            let distance = app.frame.height * 0.4 - target.frame.midY
            let step = min(max(distance, -300), 300)
            margin.press(forDuration: 0.05, thenDragTo: margin.withOffset(CGVector(dx: 0, dy: step)))
        }
        keepScreenshot("Cannot reach \(identifier)", of: app)
        XCTFail("\(identifier) cannot be reached; exists: \(target.exists)", file: file, line: line)
        return target
    }

    /// XCUITest calls a bottle hittable even when the pinned log buttons are drawn over it.
    @MainActor
    private func isCovered(_ target: XCUIElement, in app: XCUIApplication) -> Bool {
        guard target.identifier.hasPrefix("today.slot.") else { return false }
        let controls = element("today.addFull", in: app)
        return controls.exists && target.frame.maxY > controls.frame.minY
    }

    /// A tap during a scroll only stops the scroll.
    @MainActor
    private func isSettled(_ target: XCUIElement) -> Bool {
        for _ in 0..<20 {
            let frame = target.frame
            Thread.sleep(forTimeInterval: 0.1)
            if target.frame == frame { return target.isHittable }
        }
        return false
    }

    /// iOS shows its own banners, such as the one for Apple Intelligence, over the app.
    @MainActor
    private func waitForNoBanner() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let banner = element("NotificationShortLookView", in: springboard)
        XCTAssertTrue(banner.waitForNonExistence(timeout: 20), "A system banner covers the app")
    }

    /// Apple's audit gives up on a slow Mac. Issues it finds still fail, and so does a third timeout.
    @MainActor
    private func auditRetryingTimeouts(
        _ app: XCUIApplication,
        for types: XCUIAccessibilityAuditType,
        handler: @escaping (XCUIAccessibilityAuditIssue) throws -> Bool
    ) throws {
        for _ in 0..<2 {
            do {
                return try app.performAccessibilityAudit(for: types, handler)
            } catch let error as NSError where error.domain.hasSuffix("accessibilityAudit") && error.code == -56 {
                Thread.sleep(forTimeInterval: 5)
            }
        }
        try app.performAccessibilityAudit(for: types, handler)
    }

    /// Audits the page at the top, then further down, and fails for every issue with the element it is on.
    /// Two system effects are left out: navigation bar buttons do not scale with Dynamic Type, and text
    /// fading under the top or tab bar has low contrast. Another pass checks that text clear of the bars.
    @MainActor
    func audit(_ app: XCUIApplication, named name: String) throws {
        // Report every issue, not only the first.
        continueAfterFailure = true
        let tabBar = app.tabBars.firstMatch
        for pass in 1...(tabBar.exists ? 3 : 1) {
            if pass > 1 {
                let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
                middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -300)))
                // Text still moving is measured against the wrong pixels.
                Thread.sleep(forTimeInterval: 2)
            }
            waitForNoBanner()
            keepScreenshot("\(name) \(pass)", of: app)
            let fade = tabBar.exists ? tabBar.frame.minY - 80 : .infinity
            let bar = app.navigationBars.firstMatch
            let barFrame = bar.exists ? bar.frame : .null
            // At the top of the page nothing slides under the title bar.
            let topFade = pass == 1 ? -CGFloat.infinity : (bar.exists ? barFrame.maxY + 90 : 60)
            // The other checks change the text size, which scrolls the page back to the top.
            try auditRetryingTimeouts(app, for: pass == 1 ? .all : .contrast) { issue in
                let frame = issue.element?.frame ?? .null
                if issue.auditType == .dynamicType, !frame.isNull, barFrame.contains(frame) { return true }
                let isFading = !frame.isNull && (frame.maxY > fade || frame.minY < topFade)
                // The pinned log buttons always sit in that zone, in front of whatever fades.
                let isPinned = Self.pinned.contains(issue.element?.identifier ?? "")
                if issue.auditType == .contrast, isFading, !isPinned { return true }
                let label = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \(frame)" } ?? "unknown"
                XCTFail("\(name) \(pass): \(issue.compactDescription) | \(label) | \(issue.detailedDescription)")
                return true
            }
        }
    }

    @MainActor
    func tap(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        scrollTo(identifier, in: app, file: file, line: line).tap()
    }

    /// Deletes the field's text from its end, then types the new value.
    @MainActor
    func replaceText(_ identifier: String, with text: String, in app: XCUIApplication) {
        let field = scrollTo(identifier, in: app)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + text)
    }

    @MainActor
    func keepScreenshot(_ name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
