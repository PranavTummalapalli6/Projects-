import XCTest
@testable import BodhKit

final class RevealVideoRegistryTests: XCTestCase {
    func testElephantHasAVideo() throws {
        let s = try XCTUnwrap(RevealVideoRegistry.spec(for: .royalElephant))
        XCTAssertEqual(s.resource, "royal_elephant")
        XCTAssertLessThan(s.scrubEnd, s.settleAt)
        XCTAssert((0...1).contains(s.cropAlignX))
    }

    func testScrubTimeIsClampedAndNeverNaN() throws {
        let s = try XCTUnwrap(RevealVideoRegistry.spec(for: .royalElephant))
        XCTAssertEqual(s.scrubTime(forProgress: 0), 0)
        XCTAssertEqual(s.scrubTime(forProgress: 1), s.scrubEnd)
        XCTAssertEqual(s.scrubTime(forProgress: 2), s.scrubEnd)
        XCTAssertEqual(s.scrubTime(forProgress: -1), 0)
        XCTAssertEqual(s.scrubTime(forProgress: .nan), 0)
        XCTAssertEqual(s.scrubTime(forProgress: 0.5), s.scrubEnd / 2, accuracy: 1e-9)
    }

    func testSecondsUntilSettle() throws {
        let s = try XCTUnwrap(RevealVideoRegistry.spec(for: .royalElephant))
        XCTAssertEqual(s.secondsUntilSettle(from: 0), s.settleAt)
        XCTAssertEqual(s.secondsUntilSettle(from: s.settleAt + 3), 0)
        XCTAssertEqual(s.secondsUntilSettle(from: .nan), 0)
    }

    func testOnlyRevealsWithClipsAreListed() {
        XCTAssertNil(RevealVideoRegistry.spec(for: .conchShell))
        XCTAssertNil(RevealVideoRegistry.spec(for: .trishul))
    }

    /// The 21 Google Vids clips (elephant + 02-21, 14 Dec 2026).
    func testTwentyOneClipsAreListed() {
        XCTAssertEqual(RevealVideoRegistry.specs.count, 21)
        let withClips = RevealKind.allCases.prefix(21)
        XCTAssertEqual(Set(RevealVideoRegistry.specs.keys), Set(withClips), "royalElephant ... mangoGrove")
        XCTAssertEqual(Set(RevealVideoRegistry.specs.values.map(\.resource)).count, 21, "each clip is its own file")
    }

    /// The gesture drives the build-up, then the clip plays on and calms before the quote:
    /// 0 < scrubEnd < settleAt, and the quote appears before the 6 s clip ends.
    func testEveryClipHasSaneTiming() {
        for (kind, s) in RevealVideoRegistry.specs {
            let length = kind == .royalElephant ? 8.0 : 6.0
            XCTAssertGreaterThan(s.scrubEnd, 0, "\(kind)")
            XCTAssertLessThan(s.scrubEnd + 1, s.settleAt, "\(kind): at least a second plays by itself")
            XCTAssertLessThanOrEqual(s.settleAt, length - 0.5, "\(kind): quote appears before the clip ends")
        }
    }

    /// Quote placement: the box (about 36% of the screen tall, centred on the clip's empty
    /// space, clamped to the safe area) stays clear of the status bar and the tab bar on a
    /// small and a large phone, and the empty space is wide enough to centre it.
    func testEveryClipPlacesTheQuoteBoxOnScreen() {
        for (kind, s) in RevealVideoRegistry.specs {
            let a = s.quoteArea
            XCTAssertTrue(0 <= a.x0 && a.x0 < a.x1 && a.x1 <= 1 && 0 <= a.y0 && a.y0 < a.y1 && a.y1 <= 1, "\(kind)")
            XCTAssertGreaterThanOrEqual(a.x1 - a.x0, 0.48, "\(kind): empty space too narrow")
            for (w, h, top, bottom) in [(375.0, 667.0, 20.0, 49.0 + 0), (402.0, 874.0, 62.0, 34.0 + 49)] {
                let r = s.quoteRect(inWidth: w, height: h)
                let box = 0.36 * h
                let y = min(max(r.midY - box / 2, top + 8), h - bottom - 8 - box)
                XCTAssertLessThan(abs(y + box / 2 - r.midY), h * 0.12,
                                  "\(kind) on \(w)x\(h): the box drifts too far from the empty space")
                XCTAssertGreaterThan(r.width, w * 0.3, "\(kind) on \(w)x\(h)")
            }
        }
    }

    func testFluteMusicReplacesTheClipSoundFromHalfASecond() throws {
        let s = try XCTUnwrap(RevealVideoRegistry.spec(for: .flute))
        XCTAssertEqual(s.soundtrack, "flute_raga")
        XCTAssertEqual(s.soundtrackStart, 0.5)
        XCTAssertEqual(s.secondsUntilSoundtrack(from: 0.4)!, 0.1, accuracy: 1e-9)
        XCTAssertEqual(s.secondsUntilSoundtrack(from: 2), 0)
        XCTAssertEqual(s.secondsUntilSoundtrack(from: .nan), 0.5)
        XCTAssertLessThan(s.scrubEnd, s.soundtrackStart, "the golden air starts after the gesture, with the music")
        XCTAssertNil(RevealVideoRegistry.spec(for: .bananaLeaf)?.soundtrack, "other clips keep their own sound")
    }

    func testQuoteRectOnAnIPhoneSitsInTheSky() throws {
        let s = try XCTUnwrap(RevealVideoRegistry.spec(for: .royalElephant))
        // iPhone 15 Pro, 393 x 852 points: the clip is wider than the screen, so it is cropped mostly from the left.
        let f = s.frame(inWidth: 393, height: 852)
        XCTAssertEqual(f.height, 852, accuracy: 0.01)
        XCTAssertEqual(f.width, 852 * 1080 / 1920, accuracy: 0.01)
        XCTAssertEqual(f.x, (393 - f.width) * 0.85, accuracy: 0.01)
        let r = s.quoteRect(inWidth: 393, height: 852)
        XCTAssertEqual(r.y, 85.2, accuracy: 0.01)
        XCTAssertEqual(r.height, 852 * 0.38, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(r.x, 0)
        XCTAssertLessThanOrEqual(r.x + r.width, 393)
        XCTAssertGreaterThan(r.width, 300)
    }

    func testQuoteRectNeverLeavesTheContainer() {
        let s = RevealVideoSpec(resource: "x", pixelSize: CGSizeValue(width: 1080, height: 1920), scrubEnd: 1, settleAt: 2,
                                cropAlignX: 0, quoteArea: UnitRect(x0: 0, y0: 0, x1: 1, y1: 1))
        for (w, h) in [(320.0, 568.0), (430.0, 932.0), (1024.0, 768.0), (0.0, 0.0)] {
            let r = s.quoteRect(inWidth: w, height: h)
            XCTAssertGreaterThanOrEqual(r.x, 0); XCTAssertGreaterThanOrEqual(r.y, 0)
            XCTAssertLessThanOrEqual(r.x + r.width, w + 0.001); XCTAssertLessThanOrEqual(r.y + r.height, h + 0.001)
        }
    }

    func testStillLayoutsKeepTheQuoteOnScreen() {
        XCTAssertEqual(RevealStillRegistry.specs.count, 11)
        for (kind, spec) in RevealStillRegistry.specs {
            XCTAssertTrue(RevealLayout.hasPainting(kind))
            for (w, h) in [(320.0, 568.0), (402.0, 874.0), (1024.0, 768.0)] {
                let r = spec.quoteRect(inWidth: w, height: h)
                XCTAssertGreaterThanOrEqual(r.x, 0, "\(kind)"); XCTAssertGreaterThanOrEqual(r.y, 0, "\(kind)")
                XCTAssertLessThanOrEqual(r.x + r.width, w + 0.001, "\(kind)"); XCTAssertLessThanOrEqual(r.y + r.height, h + 0.001, "\(kind)")
                XCTAssertGreaterThan(r.width, 0, "\(kind)"); XCTAssertGreaterThan(r.height, 0, "\(kind)")
            }
        }
    }

    func testStepwellQuoteSitsOverThePool() {
        // The clip ends looking down into the pool, which fills 38-85% of the frame.
        XCTAssertNil(RevealStillRegistry.spec(for: .stepwell), "the clip replaced the still")
        let r = RevealLayout.quoteRect(for: .stepwell, width: 402, height: 874)!
        XCTAssertGreaterThan(r.y, 874 * 0.37)
        XCTAssertGreaterThan(r.midY, 874 * 0.55)
        XCTAssertNil(RevealLayout.quoteRect(for: .conchShell, width: 402, height: 874), "drawn reveals keep the centred area")
    }
}
