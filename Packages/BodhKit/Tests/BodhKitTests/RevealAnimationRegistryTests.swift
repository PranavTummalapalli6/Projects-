import XCTest
@testable import BodhKit

final class RevealAnimationRegistryTests: XCTestCase {
    func testEveryRevealHasAnEntryWithUniqueResourceAndOrder() {
        let all = RevealAnimationRegistry.all
        XCTAssertEqual(all.count, 35)
        XCTAssertEqual(Set(all.map(\.riveResource)).count, 35)
        XCTAssertEqual(all.map(\.buildOrder), Array(1...35))
    }

    func testFlagshipOrderMatchesBrief() {
        let first = RevealAnimationRegistry.all.prefix(6).map(\.kind)
        XCTAssertEqual(first, [.royalElephant, .dancingPeacock, .wisdomPack, .bananaLeaf, .bloomingLotus, .bengalTiger])
    }

    func testNames() {
        XCTAssertEqual(RevealAnimationRegistry.resourceName(for: .royalElephant), "royal_elephant")
        XCTAssertEqual(RevealAnimationRegistry.resourceName(for: .palmLeafManuscript), "palm_leaf_manuscript")
        XCTAssertEqual(RevealAnimationRegistry.artboardName(for: .royalElephant), "RoyalElephant")
    }

    func testNothingIsProductionReadyWithoutApprovedArt() {
        // No artwork has been generated or approved yet, so nothing may replace the Canvas scenes.
        for e in RevealAnimationRegistry.all {
            XCTAssertLessThan(e.status, .published, "\(e.kind) claims a status there is no evidence for")
        }
    }

    func testFallbackRules() {
        // Missing .riv always falls back, even with the preview override.
        XCTAssertFalse(RevealAnimationRegistry.shouldUseRive(for: .royalElephant, resourceExists: false, allowUnapprovedPreview: true))
        // Not production-ready: Release never uses Rive.
        XCTAssertFalse(RevealAnimationRegistry.shouldUseRive(for: .royalElephant, resourceExists: true))
        // Below `implemented`, not even a development preview uses Rive.
        XCTAssertFalse(RevealAnimationRegistry.shouldUseRive(for: .bananaLeaf, resourceExists: true, allowUnapprovedPreview: true))
    }

    func testStatusOrdering() {
        XCTAssertLessThan(AnimationProductionStatus.scaffolding, .awaitingArt)
        XCTAssertLessThan(AnimationProductionStatus.locallyTested, .published)
        XCTAssertLessThan(AnimationProductionStatus.visuallyApproved, .productionReady)
        XCTAssertEqual(AnimationProductionStatus.allCases.count, 8)
    }

    func testBlendValueClampsAndHandlesNaN() {
        XCTAssertEqual(RevealContract.blendValue(forProgress: -1), 0)
        XCTAssertEqual(RevealContract.blendValue(forProgress: 0.5), 50)
        XCTAssertEqual(RevealContract.blendValue(forProgress: 4), 100)
        XCTAssertEqual(RevealContract.blendValue(forProgress: .nan), 0)
    }

    func testContractNamesMatchTheRiveSource() throws {
        // The scaffold RML in Animations/RiveSource must declare every contract property.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Animations/RiveSource/royal_elephant/scene.rml")
        let rml = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(rml.contains("name=\"\(RevealContract.viewModel)\""))
        XCTAssertTrue(rml.contains("name=\"\(RevealContract.stateMachine)\""))
        XCTAssertTrue(rml.contains("name=\"RoyalElephant\""))
        for p in RevealContract.inputs + RevealContract.outputs {
            XCTAssertTrue(rml.contains("name=\"\(p)\""), "missing \(p)")
        }
    }
}
