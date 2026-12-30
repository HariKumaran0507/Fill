import XCTest

/// Shared launch, lookup, wait and screenshot helpers. Holds no tests.
/// Default profile: 180 lb, 24 oz, wake 7:30, sleep 23:30, so cutoff 22:00 and target 4.5 bottles / 108 oz.
class FlowTestCase: XCTestCase {
    static let timeout: TimeInterval = 10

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

    /// Scrolls down, then back up, until the element can be tapped.
    @MainActor
    @discardableResult
    func scrollTo(
        _ identifier: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        let target = element(identifier, in: app)
        _ = target.waitForExistence(timeout: 3)
        for attempt in 0..<30 {
            if target.exists && target.isHittable { return target }
            if attempt < 15 {
                app.swipeUp()
            } else {
                app.swipeDown()
            }
        }
        XCTFail("\(identifier) cannot be reached; exists: \(target.exists)", file: file, line: line)
        return target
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
