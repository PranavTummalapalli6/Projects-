import XCTest
@testable import BodhKit

/// The Collection, Friends and widget badges show a crop of each reveal's own painting.
final class RevealEmblemTests: XCTestCase {
    func testEveryRevealHasItsOwnBadgePainting() throws {
        var seen = Set<Data>()
        for kind in RevealKind.allCases {
            let url = try XCTUnwrap(kind.emblemURL, "\(kind) has no badge painting")
            let data = try Data(contentsOf: url)
            XCTAssertGreaterThan(data.count, 2_000, "\(kind) badge looks empty")
            XCTAssertTrue(seen.insert(data).inserted, "\(kind) reuses another reveal's badge")
            XCTAssertNotNil(kind.emblemArt, "\(kind) badge did not decode")
        }
    }

    func testSoundTipShowsUntilDismissed() {
        let defaults = UserDefaults(suiteName: "emblem-tests-\(UUID())")!
        let settings = SharedSettings(defaults: defaults)
        XCTAssertFalse(settings.soundTipDismissed)
        XCTAssertTrue(settings.soundEnabled)
        settings.soundTipDismissed = true
        XCTAssertTrue(SharedSettings(defaults: defaults).soundTipDismissed)
    }
}
