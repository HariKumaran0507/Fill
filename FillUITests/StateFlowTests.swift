import XCTest

/// States that need a permission, a mute or an earlier day, set through launch arguments.
final class StateFlowTests: FlowTestCase {
    @MainActor
    func testAllowedNotificationsShowTheNextNudge() {
        let app = launch(at: "12:00", extra: ["-uiTestNotifications", "allowed"])
        assertText("Next nudge around", in: app)
        XCTAssertFalse(element("today.notificationsOff", in: app).exists)
        assertText("Then ", in: app)
        keepScreenshot("Next nudge", of: app)
        for _ in 0..<5 { tap("today.addFull", in: app) }
        assertGone("today.laterNudges", in: app)
    }

    /// The permission prompt itself needs an iPhone.
    @MainActor
    func testAlarmIsOfferedAndOff() {
        let app = launch()
        tap("today.profile", in: app)
        let toggle = scrollTo("profile.alarm", in: app)
        XCTAssertEqual(toggle.value as? String, "0")
        keepScreenshot("ALM-1 alarm off", of: app)
    }

    @MainActor
    func testDeniedNotificationsLinkToSettings() {
        let app = launch(at: "12:00", extra: ["-uiTestNotifications", "denied"])
        assertExists("today.notificationsOff", in: app)
        assertText("Open Settings", in: app)
        XCTAssertFalse(element("today.enableNudges", in: app).exists)
        keepScreenshot("Notifications denied", of: app)
    }

    /// Muted at 21:00, so the 22:00 cutoff ends it and nothing resumes today.
    @MainActor
    func testMuteNearBedtimeIsSilentUntilMorning() {
        let app = launch(at: "21:00", extra: ["-uiTestNotifications", "allowed", "-uiTestMuted"])
        assertLabel("today.status", "Muted", in: app)
        assertText("No more nudges today", in: app)
        keepScreenshot("FLO-5 muted to cutoff", of: app)
    }

    @MainActor
    func testMuteShowsWhenNudgesResume() {
        let app = launch(at: "12:00", extra: ["-uiTestNotifications", "allowed", "-uiTestMuted"])
        assertLabel("today.status", "Muted", in: app)
        assertText("Nudges resume at", in: app)
        keepScreenshot("Status Muted", of: app)
    }

    /// 107 oz plus three quarters of a 24 oz bottle rounds to 5 bottles.
    @MainActor
    func testAlcoholCarriesOverAndCanBeRemoved() {
        let app = launch(at: "08:00", extra: ["-uiTestDrankYesterday"])
        assertToday("0 / 5", "0 / 120 oz", in: app)
        assertExists("today.carryOver", in: app)
        XCTAssertFalse(element("today.chip.alcoholLastNight", in: app).exists)
        keepScreenshot("FLO-8 carry-over", of: app)
        tap("today.carryOver.remove", in: app)
        assertToday("0 / 4.5", "0 / 108 oz", in: app)
        assertGone("today.carryOver", in: app)
        assertExists("today.chip.alcoholLastNight", in: app)
    }

    @MainActor
    func testReopenedCheckInCollapsesOnTheFirstLog() {
        let app = launch(at: "08:00")
        tap("today.checkIn.close", in: app)
        tap("today.checkIn.edit", in: app)
        assertExists("today.chip.workout", in: app)
        tap("today.addFull", in: app)
        assertGone("today.chip.workout", in: app)
    }

    /// 5 bottles yesterday and the day before that hit; the others do not.
    @MainActor
    func testFullWeekChart() {
        let day = 1440
        let logs = [6, 5, 4, 3].map { $0 * day } + (0..<5).flatMap { [2 * day + $0, day + $0] } + [10]
        let app = launch(at: "15:00", logs: logs)
        app.tabBars.buttons["Week"].tap()
        assertLabel("week.hitRate", "2 / 7", in: app)
        // 4 single bottles, two days of 5, and 1 today.
        assertLabel("week.average", "2.1 btl", in: app)
        keepScreenshot("Week seven days", of: app)
    }

    @MainActor
    func testProfileChoicesAreSaved() {
        let app = launch()
        tap("today.profile", in: app)
        let protein = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'High-protein'")).firstMatch
        XCTAssertTrue(protein.waitForExistence(timeout: Self.timeout))
        tap("profile.intensity.gentle", in: app)
        scrollTo("profile.target", in: app)
        let decrement = NSPredicate(format: "label ENDSWITH 'Decrement' OR identifier ENDSWITH 'Decrement'")
        app.buttons.matching(decrement).firstMatch.tap()
        tap("profile.done", in: app)
        assertToday("0 / 4", "0 / 96 oz", in: app)

        tap("today.profile", in: app)
        XCTAssertTrue(scrollTo("profile.intensity.gentle", in: app).isSelected)
        tap("profile.calculation", in: app)
        assertText("not medical advice", in: app)
        keepScreenshot("PRO-7 calculation", of: app)
    }

    @MainActor
    private func assertText(
        _ text: String,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let match = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text))
        XCTAssertTrue(
            match.firstMatch.waitForExistence(timeout: Self.timeout), "\(text) is missing", file: file, line: line
        )
    }
}
