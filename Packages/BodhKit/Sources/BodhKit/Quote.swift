import Foundation

public enum Scripture: String, Codable, CaseIterable, Sendable {
    case bhagavadGita
    case valmikiRamayana

    public var displayName: String {
        switch self {
        case .bhagavadGita: return "Bhagavad Gita"
        case .valmikiRamayana: return "Valmiki Ramayana"
        }
    }
}

/// How the quote text relates to the source translation.
public enum QuoteClassification: String, Codable, Sendable {
    case verbatimTranslation, verbatimExcerpt, originalRendering, modernParaphrase, editorialInterpretation

    /// Only verbatim text may be shown inside quotation marks.
    public var isVerbatim: Bool { self == .verbatimTranslation || self == .verbatimExcerpt }

    public var label: String {
        switch self {
        case .verbatimTranslation: return "Verbatim translation"
        case .verbatimExcerpt: return "Verbatim excerpt"
        case .originalRendering: return "Original rendering"
        case .modernParaphrase: return "Modern paraphrase"
        case .editorialInterpretation: return "Editorial interpretation"
        }
    }
}

public struct LineRange: Codable, Hashable, Sendable {
    public let start: Int
    public let end: Int
}

public struct Quote: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let scripture: Scripture
    public let shortText: String
    public let fullTranslation: String
    public let originalSanskrit: String?
    public let transliteration: String?
    public let chapter: Int?
    public let chapterTitle: String?
    public let verseStart: Int?
    public let verseEnd: Int?
    public let kanda: String?
    public let kandaNumber: Int?
    public let sarga: Int?
    public let sargaTitle: String?
    public let sourceLines: LineRange?
    public let speaker: String?
    public let listener: String?
    public let translator: String
    public let edition: String
    public let publicationYear: Int
    public let sourceURL: URL
    public let licenseStatus: String
    public let licenseEvidence: String
    public let quoteClassification: QuoteClassification
    public let themes: [String]
    public let context: String?
    public let editorialMeaning: String?
    public let wordCount: Int
    public let verificationStatus: String
    public let contentVersion: String

    public var isProductionApproved: Bool {
        verificationStatus == "approved" && licenseStatus == "publicDomain"
    }

    /// "Bhagavad Gita 2.47" or "Ramayana · Ayodhya Kanda, Section 109".
    public var compactCitation: String {
        switch scripture {
        case .bhagavadGita:
            let v = verseStart.map(String.init) ?? "?"
            if let e = verseEnd, let s = verseStart, e != s { return "Bhagavad Gita \(chapter ?? 0).\(s)–\(e)" }
            return "Bhagavad Gita \(chapter ?? 0).\(v)"
        case .valmikiRamayana:
            return "Ramayana · \(kanda ?? "Book \(kandaNumber ?? 0)"), Section \(sarga ?? 0)"
        }
    }

    /// Full citation including translator and edition.
    public var fullCitation: String {
        switch scripture {
        case .bhagavadGita:
            return "\(compactCitation) (\(chapterTitle ?? "")). Tr. \(translator), \(edition), \(publicationYear)."
        case .valmikiRamayana:
            return "Valmiki Ramayana, \(kanda ?? "Book \(kandaNumber ?? 0)"), section \(sarga ?? 0) in Dutt's numbering. Tr. \(translator), \(edition), \(publicationYear)."
        }
    }

    /// Text suitable for sharing as plain text.
    public var shareText: String {
        let body = quoteClassification.isVerbatim ? "“\(shortText)”" : "\(shortText) (\(quoteClassification.label))"
        var s = "\(body)\n— \(compactCitation)"
        if let speaker { s += ", \(speaker)" }
        s += "\nTr. \(translator)"
        return s
    }
}

public struct QuoteDataset: Codable, Sendable {
    public let contentVersion: String
    public let quotes: [Quote]
}
