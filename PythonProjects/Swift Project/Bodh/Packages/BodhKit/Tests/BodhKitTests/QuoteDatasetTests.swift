import XCTest
@testable import BodhKit

final class QuoteDatasetTests: XCTestCase {
    let lib = QuoteLibrary.bundled

    func testBundledDatasetLoadsAndIsApproved() {
        XCTAssertGreaterThanOrEqual(lib.quotes.count, 365, "one quote for every day of the year")
        XCTAssertTrue(lib.quotes.allSatisfy(\.isProductionApproved))
    }

    func testEveryQuoteHasCompleteCitation() {
        for q in lib.quotes {
            XCTAssertFalse(q.translator.isEmpty, q.id)
            XCTAssertFalse(q.edition.isEmpty, q.id)
            XCTAssertFalse(q.licenseEvidence.isEmpty, q.id)
            XCTAssertTrue(q.quoteClassification.isVerbatim, "\(q.id) must be verbatim in v1")
            switch q.scripture {
            case .bhagavadGita:
                XCTAssertNotNil(q.chapter, q.id); XCTAssertNotNil(q.verseStart, q.id)
                XCTAssertTrue((1...18).contains(q.chapter!), q.id)
                XCTAssertTrue(q.id.hasPrefix("BG-"), q.id)
            case .valmikiRamayana:
                XCTAssertNotNil(q.kanda, q.id); XCTAssertNotNil(q.sarga, q.id)
                XCTAssertTrue((1...7).contains(q.kandaNumber ?? 0), q.id)
                XCTAssertTrue(q.id.hasPrefix("VR-"), q.id)
            }
        }
    }

    func testShortTextIsVerbatimPartOfFullTranslation() {
        // An excerpt is marked with "…" where it was cut; the rest must appear word for word.
        func n(_ s: String) -> String {
            s.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "“", with: "").replacingOccurrences(of: "”", with: "")
                .replacingOccurrences(of: "\"", with: "").replacingOccurrences(of: "…", with: "")
                .split(separator: " ").joined(separator: " ").lowercased()
        }
        for q in lib.quotes {
            XCTAssertTrue(n(q.fullTranslation).contains(n(q.shortText)), q.id)
            if q.shortText.contains("…") { XCTAssertEqual(q.quoteClassification, .verbatimExcerpt, q.id) }
        }
    }

    func testNoDuplicatesAndLengthLimits() {
        XCTAssertEqual(Set(lib.quotes.map(\.id)).count, lib.quotes.count)
        XCTAssertEqual(Set(lib.quotes.map { $0.shortText.lowercased() }).count, lib.quotes.count)
        for q in lib.quotes { XCTAssertTrue((6...45).contains(q.wordCount), "\(q.id) has \(q.wordCount) words") }
    }

    func testTranslatorsAreTheIndianPublicDomainEditions() {
        for q in lib.quotes {
            switch q.scripture {
            case .bhagavadGita: XCTAssertEqual(q.translator, "Kashinath Trimbak Telang", q.id)
            case .valmikiRamayana: XCTAssertEqual(q.translator, "Manmatha Nath Dutt", q.id)
            }
            XCTAssertLessThan(q.publicationYear, 1931, q.id)
        }
    }

    func testEveryQuoteHasAShortEditorialMeaning() {
        for q in lib.quotes {
            guard let m = q.editorialMeaning else { XCTFail("\(q.id) has no meaning"); continue }
            XCTAssertFalse(m.isEmpty, q.id)
            XCTAssertLessThanOrEqual(m.split(separator: " ").count, 45, q.id)
            XCTAssertNotEqual(m, q.shortText, q.id)
        }
    }

    func testBothScripturesRepresented() {
        XCTAssertFalse(lib.pool(for: .gitaOnly).isEmpty)
        XCTAssertFalse(lib.pool(for: .ramayanaOnly).isEmpty)
        XCTAssertEqual(lib.pool(for: .both).count, lib.quotes.count)
    }
}
