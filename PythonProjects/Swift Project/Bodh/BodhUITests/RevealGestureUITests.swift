import XCTest

/// Every reveal, and its replay, starts from ONE natural attempt at the gesture its prompt asks
/// for (owner, 14 Dec 2026: the cow's replay only started on the third tap). A replay must also
/// wait: it never plays by itself.
final class RevealGestureUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    /// RevealKind raw value -> its RevealInteraction (kept in step with RevealKind.interaction).
    static let reveals: [(String, String)] = [
        ("royalElephant", "dragUp"), ("bananaLeaf", "pinchOut"), ("dancingPeacock", "pinchOut"),
        ("wisdomPack", "dragHorizontal"), ("bloomingLotus", "hold"), ("flute", "trace"),
        ("bengalTiger", "dragHorizontal"), ("pichwaiCow", "taps"), ("floatingDiya", "hold"),
        ("rangoli", "trace"), ("palmLeafManuscript", "dragDown"), ("monsoon", "tilt"),
        ("himalayanSunrise", "dragUp"), ("templeDoors", "dragOutward"), ("stepwell", "dragDown"),
        ("banyanTree", "taps"), ("riverJourney", "tilt"), ("jaliWindow", "dragHorizontal"),
        ("silkTextile", "dragDown"), ("pottersWheel", "rotate"), ("mangoGrove", "dragHorizontal"),
        ("conchShell", "rotate"), ("goldenMandala", "rotate"), ("indianKite", "dragUp"),
        ("trishul", "dragUp"), ("shieldAndSword", "dragUp"), ("gada", "dragDown"),
        ("bowAndArrow", "dragDown"), ("fishTarget", "taps"), ("madhubaniFish", "dragUp"),
        ("turtle", "dragDown"), ("veena", "trace"), ("warliVillage", "trace"),
        ("riverCrocodile", "dragHorizontal"), ("spottedDeer", "taps"),
        ("fullMoon", "hold"), ("risingSun", "dragUp"),
    ]

    func testEveryRevealAndReplayStartsFromOneGesture() {
        var failures: [String] = []
        // `TEST_RUNNER_REVEAL_ONLY=<kind>[,<kind>...]` on the xcodebuild line checks just those reveals.
        let only = ProcessInfo.processInfo.environment["REVEAL_ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
        for (kind, interaction) in Self.reveals where only == nil || only!.contains(kind) {
            let app = XCUIApplication()
            app.launchArguments = ["-UITestMode", "-ResetState"]
            app.launchEnvironment["BODH_FORCE_REVEAL"] = kind
            app.launch()
            app.buttons["onboarding.begin"].tap()
            app.buttons["onboarding.skipReminder"].tap()
            app.buttons["onboarding.guest"].tap()
            guard app.buttons["reveal.button"].waitForExistence(timeout: 8) else { failures.append("\(kind): reveal screen missing"); continue }
            sleep(1)

            // First reveal: one gesture.
            perform(interaction, in: app)
            guard app.buttons["today.replay"].waitForExistence(timeout: 15) else {
                failures.append("\(kind) (\(interaction)): first reveal did not start from one gesture"); continue
            }

            // Replay: waits by itself, then starts from one gesture.
            app.buttons["today.replay"].tap()
            guard app.buttons["reveal.closeReplay"].waitForExistence(timeout: 8) else { failures.append("\(kind): replay did not open"); continue }
            sleep(3)
            if !app.buttons["reveal.closeReplay"].exists { failures.append("\(kind): replay played by itself"); continue }
            if !app.buttons["reveal.button"].exists { failures.append("\(kind): replay has no Reveal wisdom button") }
            perform(interaction, in: app)
            let gone = NSPredicate(format: "exists == false")
            let w = XCTNSPredicateExpectation(predicate: gone, object: app.buttons["reveal.closeReplay"])
            if XCTWaiter.wait(for: [w], timeout: 15) != .completed || !app.buttons["today.replay"].waitForExistence(timeout: 8) {
                failures.append("\(kind) (\(interaction)): replay did not start from one gesture")
            }
            app.terminate()
        }
        XCTAssertTrue(failures.isEmpty, "\n" + failures.joined(separator: "\n"))
    }

    /// One ordinary attempt at each gesture, as a person would make it.
    private func perform(_ interaction: String, in app: XCUIApplication) {
        func p(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        switch interaction {
        case "dragUp": p(0.5, 0.72).press(forDuration: 0.05, thenDragTo: p(0.5, 0.32))
        case "dragDown": p(0.5, 0.30).press(forDuration: 0.05, thenDragTo: p(0.5, 0.70))
        case "dragHorizontal": p(0.2, 0.6).press(forDuration: 0.05, thenDragTo: p(0.8, 0.6))
        case "dragOutward": p(0.5, 0.6).press(forDuration: 0.05, thenDragTo: p(0.9, 0.6))
        case "pinchOut": app.windows.firstMatch.pinch(withScale: 2.5, velocity: 2)
        case "hold": p(0.5, 0.55).press(forDuration: 2.2)
        case "taps": p(0.5, 0.55).tap()
        case "trace": p(0.15, 0.6).press(forDuration: 0.05, thenDragTo: p(0.85, 0.5))   // ~0.7 of the width, once
        case "rotate": p(0.15, 0.52).press(forDuration: 0.05, thenDragTo: p(0.85, 0.52)) // a half-turn sweep past the centre
        case "tilt": p(0.5, 0.35).press(forDuration: 0.05, thenDragTo: p(0.5, 0.72))     // no motion on the simulator: drag
        default: XCTFail("unknown interaction \(interaction)")
        }
    }
}
