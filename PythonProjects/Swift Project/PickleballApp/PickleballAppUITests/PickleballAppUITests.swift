import XCTest

/// Runs against the offline demo backend at a fixed location next to "Laurel Creek Park"
/// (see AppEnvironment `-uiTesting`). No network or permission prompts involved.
final class PickleballAppUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func testMapShowsRecommendationsAndFacilitySheet() {
        // On arrival the one-tap question takes the bottom slot; "Not now" reveals the recommendations.
        let dismiss = app.buttons["promptDismiss"]
        if dismiss.waitForExistence(timeout: 6) { dismiss.tap() }
        let strip = app.descendants(matching: .any)["recommendationStrip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 10), "recommendation cards should appear")
        let marker = app.buttons["marker_Laurel Creek Park"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5))
        marker.tap()
        XCTAssertTrue(app.buttons["directionsButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["detailsButton"].exists)
        app.buttons["detailsButton"].tap()
        XCTAssertTrue(app.staticTexts["Availability"].waitForExistence(timeout: 5))
    }

    func testArrivalPromptIsOneTap() {
        let card = app.descendants(matching: .any)["promptCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "arriving at a court shows one contextual question")
        let answer = app.buttons["answer_none"].exists ? app.buttons["answer_none"] : app.buttons["answer_courts_open"]
        XCTAssertTrue(answer.waitForExistence(timeout: 3))
        answer.tap()
        XCTAssertTrue(app.staticTexts["Thanks!"].waitForExistence(timeout: 5))
    }

    func testAddCourtMinimalFlow() {
        let dismiss = app.buttons["promptDismiss"]
        if dismiss.waitForExistence(timeout: 6) { dismiss.tap() }
        let add = app.buttons["addCourtButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let useSpot = app.buttons["useThisSpot"]
        XCTAssertTrue(useSpot.waitForExistence(timeout: 5))
        useSpot.tap()
        app.buttons["2"].tap()
        app.buttons["submitCourt"].tap()
        let notDuplicate = app.buttons["notDuplicate"]
        if notDuplicate.waitForExistence(timeout: 3) { notDuplicate.tap() }
        XCTAssertTrue(app.descendants(matching: .any)["addCourtDone"].waitForExistence(timeout: 8))
    }

    func testSearchWorksWithoutLocation() {
        app.buttons["searchButton"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Oak Hollow")
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Oak Hollow'")).firstMatch.waitForExistence(timeout: 5))
    }

    func testSocialGameAndCourtBoard() {
        app.tabBars.buttons["Play"].tap()
        let signIn = app.buttons["demoSignIn"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 5))
        signIn.tap()
        let nameField = app.textFields["displayNameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Pat")
        app.buttons["saveDisplayName"].tap()

        let start = app.buttons["startGame"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        // Nearby/checked-in players are auto-filled into the 3 other slots.
        XCTAssertTrue(app.buttons["slot_1"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["slot_1"].label.contains("Guest"), "slot should be auto-filled: \(app.buttons["slot_1"].label)")
        app.buttons["confirmStartGame"].tap()

        let finish = app.buttons["finishGame"]
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        app.buttons["saveScore"].tap()
        XCTAssertTrue(app.staticTexts["11–7"].waitForExistence(timeout: 5), "game appears in history with the score")

        // Court board: profanity is masked.
        app.tabBars.buttons["Courts"].tap()
        let dismiss = app.buttons["promptDismiss"]
        if dismiss.waitForExistence(timeout: 4) { dismiss.tap() }
        let marker = app.buttons["marker_Laurel Creek Park"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5))
        marker.tap()
        app.buttons["detailsButton"].tap()
        let board = app.buttons["courtBoard"]
        if !board.waitForExistence(timeout: 3) { app.swipeUp() }
        board.tap()
        let field = app.textFields["postField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("that was fucking great")
        app.buttons["sendPost"].tap()
        XCTAssertTrue(app.staticTexts["that was ******* great"].waitForExistence(timeout: 5))
    }

    func testWeatherChatAndFriendMessages() {
        // Friend messages: sign in on the Friends tab, open the unread conversation, reply.
        app.tabBars.buttons["Friends"].tap()
        let signIn = app.buttons["demoSignIn"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 5))
        signIn.tap()
        let nameField = app.textFields["displayNameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "signing in from Friends asks for a name")
        nameField.tap()
        nameField.typeText("Pat")
        app.buttons["saveDisplayName"].tap()
        let convo = app.buttons["conversation_Jordan"]
        XCTAssertTrue(convo.waitForExistence(timeout: 5), "conversation with an unread message")
        convo.tap()
        let field = app.textFields["dmField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("See you there")
        app.buttons["sendDM"].tap()
        XCTAssertTrue(app.staticTexts["See you there"].waitForExistence(timeout: 5))

        // Weather is one tap from the map. (Going back closes the keyboard, which covers the tab bar.)
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        app.tabBars.buttons["Courts"].tap()
        let dismiss = app.buttons["promptDismiss"]
        if dismiss.waitForExistence(timeout: 4) { dismiss.tap() }
        let chip = app.buttons["weatherChip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "weather chip on the map")
        chip.tap()
        XCTAssertTrue(app.staticTexts["Best time to play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'for play right now'")).firstMatch.exists)
        app.buttons["Done"].tap()

        // Court card: weather row and a direct Chat button.
        let marker = app.buttons["marker_Laurel Creek Park"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5))
        marker.tap()
        XCTAssertTrue(app.buttons["courtWeather"].waitForExistence(timeout: 5), "weather on the court card")
        app.buttons["courtChatButton"].tap()
        XCTAssertTrue(app.staticTexts["Anyone up for doubles around 6? 3.5ish."].waitForExistence(timeout: 5), "court chat opens")
    }
}
