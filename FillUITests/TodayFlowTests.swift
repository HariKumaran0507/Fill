import XCTest

/// Pace is linear from 7:30 to 22:00 (870 min); behind or ahead means more than 0.35 bottles away.
final class TodayFlowTests: FlowTestCase {
    @MainActor
    func testMorningCheckInChangesTargetThenCollapses() {
        let app = launch(at: "08:00")
        tap("today.chip.workout", in: app)
        assertToday("0 / 5.5", "0 / 132 oz", in: app)
        keepScreenshot("FLO-2 workout chip", of: app)

        tap("today.addFull", in: app)
        assertToday("1 / 5.5", "24 / 132 oz", in: app)
        assertExists("today.checkIn.edit", in: app)
        assertGone("today.chip.workout", in: app)
        keepScreenshot("FLO-2 check-in collapsed", of: app)

        tap("today.checkIn.edit", in: app)
        assertExists("today.chip.workout", in: app)
        keepScreenshot("FLO-2 check-in reopened", of: app)
    }

    /// 30 of 870 min: expected 0.16, so 0 logged is inside the band.
    @MainActor
    func testStatusOnPace() {
        assertStatus("On pace", at: "08:00")
    }

    /// 270 of 870 min: expected 1.40 with 0 logged.
    @MainActor
    func testStatusBehindPace() {
        assertStatus("Behind pace", at: "12:00")
    }

    /// Expected 0.16 with 1 logged.
    @MainActor
    func testStatusAhead() {
        assertStatus("Ahead", at: "08:00", logs: [10])
    }

    @MainActor
    func testStatusQuietWindow() {
        assertStatus("Quiet window", at: "22:30")
    }

    @MainActor
    func testStatusGoalReached() {
        assertStatus("Goal reached", at: "15:00", logs: [10, 20, 30, 40, 50])
    }

    @MainActor
    func testHalfBottleAndUndo() {
        let app = launch()
        assertEnabled("today.undo", false, in: app)
        tap("today.addHalf", in: app)
        assertToday("0.5 / 4.5", "12 / 108 oz", in: app)
        assertEnabled("today.undo", true, in: app)
        keepScreenshot("Half bottle logged", of: app)

        tap("today.undo", in: app)
        assertToday("0 / 4.5", "0 / 108 oz", in: app)
        assertEnabled("today.undo", false, in: app)
        keepScreenshot("Half bottle undone", of: app)
    }

    /// 10 oz is 0.42 of a 24 oz bottle.
    @MainActor
    func testCustomAmount() {
        let app = launch()
        tap("today.custom", in: app)
        tap("custom.field", in: app)
        element("custom.field", in: app).typeText("10")
        tap("custom.add", in: app)
        assertToday("0.4 / 4.5", "10 / 108 oz", in: app)
        keepScreenshot("Custom 10 oz", of: app)
    }

    @MainActor
    func testCustomAmountRejectsOutOfRange() {
        let app = launch()
        tap("today.custom", in: app)
        tap("custom.field", in: app)
        let field = element("custom.field", in: app)
        field.typeText("0")
        assertEnabled("custom.add", false, in: app)
        keepScreenshot("Custom 0 oz rejected", of: app)

        field.typeText(XCUIKeyboardKey.delete.rawValue + "500")
        assertEnabled("custom.add", false, in: app)
        keepScreenshot("Custom 500 oz rejected", of: app)
    }

    @MainActor
    func testTappingSlotsFillsAndTrims() {
        let app = launch()
        tap("today.slot.3", in: app)
        assertToday("3 / 4.5", "72 / 108 oz", in: app)
        tap("today.slot.3", in: app)
        assertToday("2 / 4.5", "48 / 108 oz", in: app)
        tap("today.slot.5", in: app)
        assertToday("4.5 / 4.5", "108 / 108 oz", in: app)
        keepScreenshot("Slots filled to target", of: app)
    }

    @MainActor
    func testOverTargetKeepsCounting() {
        let app = launch(at: "15:00", logs: [10, 20, 30, 40, 50, 60])
        assertToday("6 / 4.5", "144 / 108 oz", in: app)
        scrollTo("today.slot.5", in: app)
        XCTAssertFalse(element("today.slot.6", in: app).exists)
        keepScreenshot("Over target", of: app)
    }

    /// Drinking today adds half a bottle: 5 bottles.
    @MainActor
    func testElectrolyteTipWhenDrinkingToday() {
        let app = launch(at: "08:00")
        let predicate = NSPredicate(format: "label CONTAINS[c] 'electrolyte' AND label !=[c] 'Electrolytes'")
        let tip = app.staticTexts.matching(predicate).firstMatch
        assertExists("today.chip.drinkingToday", in: app)
        XCTAssertFalse(tip.exists)

        tap("today.chip.drinkingToday", in: app)
        assertToday("0 / 5", "0 / 120 oz", in: app)
        XCTAssertTrue(tip.waitForExistence(timeout: Self.timeout))
        keepScreenshot("Electrolyte tip", of: app)

        tap("today.chip.electrolytes", in: app)
        XCTAssertTrue(tip.waitForNonExistence(timeout: Self.timeout))
    }

    @MainActor
    private func assertStatus(_ status: String, at time: String, logs: [Int] = []) {
        let app = launch(at: time, logs: logs)
        let predicate = NSPredicate(format: "exists == true AND label BEGINSWITH %@", status)
        wait(for: element("today.status", in: app), toMatch: predicate)
        keepScreenshot("Status \(status)", of: app)
    }
}
