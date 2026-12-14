import XCTest
import BodhKit
@testable import Bodh

@MainActor
final class RiveRevealControllerTests: XCTestCase {
    private var fixtures: Bundle { Bundle(for: RiveRevealControllerTests.self) }

    func testMissingFileFallsBack() async {
        let c = RiveRevealController(bundle: fixtures)
        XCTAssertFalse(c.resourceExists(for: .bengalTiger))
        await c.load(.bengalTiger, reducedMotion: false, force: true)
        XCTAssertEqual(c.state, .unavailable("no bundled .riv"))
        XCTAssertNil(c.rive)
    }

    func testUnapprovedRevealIsNotLoadedEvenWhenBundled() async {
        let c = RiveRevealController(bundle: fixtures)
        XCTAssertTrue(c.resourceExists(for: .bananaLeaf))
        await c.load(.bananaLeaf, reducedMotion: false)
        XCTAssertEqual(c.state, .unavailable("not approved for production"))
        XCTAssertNil(c.rive)
    }

    func testCorruptFileFailsWithoutCrashingAndFallsBack() async {
        let c = RiveRevealController(bundle: fixtures)
        await c.load(.royalElephant, reducedMotion: false, force: true)
        guard case .failed = c.state else { return XCTFail("expected .failed, got \(c.state)") }
        XCTAssertNil(c.rive)
        // Driving a controller with nothing loaded is a no-op, not a crash.
        c.setProgress(0.5); c.setTilt(dx: .nan, dy: 3); c.requestReveal(); c.reset()
    }

    func testRealRiveFileLoadsOnThisSimulator() async {
        let c = RiveRevealController(bundle: fixtures)
        await c.load(.bananaLeaf, reducedMotion: true, force: true)
        // rive-ios loads a real file (artboard, view model instance, state machine) on this simulator.
        XCTAssertEqual(c.state, .ready)
        XCTAssertNotNil(c.rive)
        c.setProgress(0.5); c.setTilt(dx: 0.2, dy: -0.1); c.requestReveal()
        c.unload()
        XCTAssertEqual(c.state, .idle)
        XCTAssertNil(c.rive)
    }

    func testRevealRequestIsSentOnce() {
        let c = RiveRevealController(bundle: fixtures)
        XCTAssertFalse(c.revealSent)
        c.requestReveal(); c.requestReveal()
        XCTAssertTrue(c.revealSent)
        c.reset()
        XCTAssertFalse(c.revealSent)
    }

    func testLoadIsIdempotent() async {
        let c = RiveRevealController(bundle: fixtures)
        await c.load(.bengalTiger, reducedMotion: false)
        let first = c.state
        await c.load(.bengalTiger, reducedMotion: false)
        XCTAssertEqual(c.state, first)
    }
}

@MainActor
final class RevealCompletionTests: XCTestCase {
    func testCompletionSurvivesBackgroundingAndNeverRepeats() {
        let m = RevealStateMachine()
        var fired = 0
        if m.advance(to: 0.95) { fired += 1 }
        // App backgrounded mid-animation: the stage calls finish(); completion was already counted.
        m.finish()
        XCTAssertEqual(m.phase, .completed)
        if m.advance(to: 1) { fired += 1 }
        if m.beginReveal() { fired += 1 }
        XCTAssertEqual(fired, 1)
    }

    func testSkipCompletesOnce() {
        let m = RevealStateMachine()
        XCTAssertTrue(m.beginReveal())
        XCTAssertFalse(m.beginReveal())
        m.finish()
        XCTAssertEqual(m.phase, .completed)
    }
}
