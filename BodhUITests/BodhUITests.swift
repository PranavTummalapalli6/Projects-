import XCTest

/// Runs against the in-memory backend (`-UITestMode`), with fresh state each launch.
final class BodhUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestMode", "-ResetState"] + extra
        app.launch()
        return app
    }

    private func finishOnboardingAsGuest(_ app: XCUIApplication) {
        app.buttons["onboarding.begin"].tap()
        app.buttons["onboarding.skipReminder"].tap()
        app.buttons["onboarding.guest"].tap()
    }

    func testOnboardingThenRevealWithAccessibleButton() {
        let app = launch()
        finishOnboardingAsGuest(app)
        let reveal = app.buttons["reveal.button"]
        XCTAssertTrue(reveal.waitForExistence(timeout: 5))
        reveal.tap()
        XCTAssertTrue(app.descendants(matching: .any)["quote.text"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["quote.citation"].exists)
        // After the closing animation the revealed Today screen offers save and replay.
        XCTAssertTrue(app.buttons["today.favorite"].waitForExistence(timeout: 8))
        app.buttons["today.favorite"].tap()
        XCTAssertEqual(app.buttons["today.favorite"].value as? String, "Saved")
    }

    func testRevealedQuoteSurvivesRelaunch() {
        var app = launch()
        finishOnboardingAsGuest(app)
        app.buttons["reveal.button"].tap()
        let text = app.descendants(matching: .any)["quote.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 8))
        let first = text.label
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-UITestMode"]
        app.launch()
        let again = app.descendants(matching: .any)["quote.text"]
        XCTAssertTrue(again.waitForExistence(timeout: 8))
        XCTAssertEqual(again.label, first, "the day's quote must not change")
        XCTAssertFalse(app.buttons["reveal.button"].exists, "a revealed day is not revealed again")
    }

    func testFriendReveal() {
        let app = launch()
        finishOnboardingAsGuest(app)
        app.buttons["reveal.button"].tap()
        XCTAssertTrue(app.buttons["today.favorite"].waitForExistence(timeout: 12))
        app.tabBars.buttons["Friends"].tap()
        app.buttons["friends.testSignIn"].tap()
        let watch = app.buttons["friend.watch.Asha"]
        XCTAssertTrue(watch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["friend.watch.Meera"].exists, "Meera does not share her verse")
        watch.tap()
        XCTAssertTrue(app.buttons["reveal.button"].waitForExistence(timeout: 5))
        app.buttons["reveal.button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["quote.text"].waitForExistence(timeout: 8))
        app.buttons["friendReveal.close"].tap()
        XCTAssertTrue(watch.waitForExistence(timeout: 5))
    }
}
