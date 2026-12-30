import XCTest

final class LaunchTests: XCTestCase {
    @MainActor
    func testLaunchShowsName() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Fill"].waitForExistence(timeout: 10))
    }
}
