import XCTest
import AVFoundation
import BodhKit
@testable import Bodh

@MainActor
final class VideoRevealControllerTests: XCTestCase {
    func testElephantClipIsBundledAndLoads() {
        XCTAssertNotNil(Bundle.main.url(forResource: "royal_elephant", withExtension: "mp4"))
        let c = VideoRevealController(bundle: .main)
        XCTAssertTrue(c.load(.royalElephant, reducedMotion: false))
        XCTAssertNotNil(c.player)
        XCTAssertEqual(c.player?.isMuted, true)
        XCTAssertEqual(c.spec?.resource, "royal_elephant")
    }

    /// Every reveal has a clip since 18 Dec 2026, so a bundle without the clip stands in for a missing one.
    func testRevealWithoutAClipFallsBack() {
        let c = VideoRevealController(bundle: Bundle(for: VideoRevealControllerTests.self))
        XCTAssertFalse(c.load(.conchShell, reducedMotion: false))
        XCTAssertNil(c.player)
    }

    /// Every clip (elephant + 02-21) is bundled, is a 1080 x 1920 portrait clip, loads, runs past
    /// the moment its quote appears, carries sound, and has its last frame bundled as the
    /// backdrop the quote sits on afterwards.
    func testEveryClipIsBundledPortraitWithSoundAndABackdrop() async throws {
        for (kind, spec) in RevealVideoRegistry.specs {
            let url = try XCTUnwrap(Bundle.main.url(forResource: spec.resource, withExtension: "mp4"), "\(kind) clip missing")
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration).seconds
            XCTAssertGreaterThan(duration, spec.settleAt + 0.5, "\(kind): clip ends before the quote")
            let video = try await asset.loadTracks(withMediaType: .video)
            let size = try await XCTUnwrap(video.first).load(.naturalSize)
            XCTAssertEqual(size.width, 1080, "\(kind)"); XCTAssertEqual(size.height, 1920, "\(kind)")
            let audio = try await asset.loadTracks(withMediaType: .audio)
            XCTAssertFalse(audio.isEmpty, "\(kind): no sound in the clip")
            let backdrop = try XCTUnwrap(UIImage(named: "Backdrop_\(kind.rawValue)"), "\(kind) backdrop missing")
            XCTAssertEqual(backdrop.size.width * backdrop.scale, 1080, "\(kind)")
            let c = VideoRevealController(bundle: .main)
            XCTAssertTrue(c.load(kind, reducedMotion: false), "\(kind)")
            c.unload()
        }
    }

    func testClipSoundPlaysOnlyWhenSoundIsOn() {
        let off = VideoRevealController(bundle: .main)
        off.load(.bananaLeaf, reducedMotion: false, soundOn: false)
        XCTAssertEqual(off.player?.isMuted, true)
        XCTAssertFalse(off.playsSound)
        let on = VideoRevealController(bundle: .main)
        on.load(.bananaLeaf, reducedMotion: false, soundOn: true)
        XCTAssertEqual(on.player?.isMuted, false)
        XCTAssertTrue(on.playsSound)
        let calm = VideoRevealController(bundle: .main)
        calm.load(.bananaLeaf, reducedMotion: true, soundOn: true)
        XCTAssertEqual(calm.player?.isMuted, true, "Reduce Motion shows the last frame silently")
    }

    /// The flute's own sound is replaced by the bundled bansuri music, which fits between the
    /// golden air entering the flute (0.5 s) and the end of the clip.
    func testFluteMusicIsBundledAndEndsWithTheClip() async throws {
        let spec = try XCTUnwrap(RevealVideoRegistry.spec(for: .flute))
        let music = try XCTUnwrap(Bundle.main.url(forResource: "flute_raga", withExtension: "m4a"))
        let musicLength = try await AVURLAsset(url: music).load(.duration).seconds
        let clip = try XCTUnwrap(Bundle.main.url(forResource: spec.resource, withExtension: "mp4"))
        let clipLength = try await AVURLAsset(url: clip).load(.duration).seconds
        XCTAssertLessThanOrEqual(spec.soundtrackStart + musicLength, clipLength + 0.01, "music runs past the clip")
        XCTAssertGreaterThan(spec.soundtrackStart + musicLength, clipLength - 0.6, "music stops well before the clip ends")
        let c = VideoRevealController(bundle: .main)
        c.load(.flute, reducedMotion: false, soundOn: true)
        XCTAssertEqual(c.player?.isMuted, true, "the clip's own sound is replaced")
        XCTAssertTrue(c.playsSound)
    }

    func testMissingFileFallsBack() {
        let c = VideoRevealController(bundle: Bundle(for: Self.self))   // test bundle has no clips
        XCTAssertFalse(c.load(.royalElephant, reducedMotion: false))
    }

    func testRevealIsSentOnceAndStopsScrubbing() {
        let c = VideoRevealController(bundle: .main)
        c.load(.royalElephant, reducedMotion: false)
        c.requestReveal(reducedMotion: false)
        XCTAssertTrue(c.revealSent)
        c.requestReveal(reducedMotion: false)   // no second start
        c.setProgress(0.3)                      // ignored after the reveal
        XCTAssertTrue(c.revealSent)
    }

    func testReduceMotionNeedsNoWaitBeforeTheQuote() {
        let c = VideoRevealController(bundle: .main)
        c.load(.royalElephant, reducedMotion: true)
        XCTAssertEqual(c.secondsUntilSettle, 0)
    }

    func testQuoteWaitsForTheClipToSettle() throws {
        let c = VideoRevealController(bundle: .main)
        c.load(.royalElephant, reducedMotion: false)
        let spec = try XCTUnwrap(c.spec)
        XCTAssertEqual(c.secondsUntilSettle, spec.settleAt, accuracy: 0.1)
    }

    func testUnloadClearsEverything() {
        let c = VideoRevealController(bundle: .main)
        c.load(.royalElephant, reducedMotion: false)
        c.requestReveal(reducedMotion: false)
        c.unload()
        XCTAssertNil(c.player)
        XCTAssertFalse(c.revealSent)
    }
}
