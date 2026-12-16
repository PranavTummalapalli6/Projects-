import Foundation

/// The bundled, production-approved quote pool. Loaded once; immutable.
public final class QuoteLibrary: @unchecked Sendable {
    public let contentVersion: String
    public let quotes: [Quote]
    private let byID: [String: Quote]

    public init(dataset: QuoteDataset) {
        contentVersion = dataset.contentVersion
        quotes = dataset.quotes.filter(\.isProductionApproved).sorted { $0.id < $1.id }
        byID = Dictionary(uniqueKeysWithValues: quotes.map { ($0.id, $0) })
    }

    public static let bundled: QuoteLibrary = {
        do { return try QuoteLibrary(data: Data(contentsOf: bundledURL)) }
        catch { fatalError("Bundled quotes.json is missing or invalid: \(error)") }
    }()

    public static var bundledURL: URL {
        Bundle.module.url(forResource: "quotes", withExtension: "json")!
    }

    public convenience init(data: Data) throws {
        self.init(dataset: try JSONDecoder().decode(QuoteDataset.self, from: data))
    }

    public func quote(id: String) -> Quote? { byID[id] }

    public func pool(for preference: ScripturePreference) -> [Quote] {
        quotes.filter { preference.allows($0.scripture) }
    }

    public var allThemes: [String] { Array(Set(quotes.flatMap(\.themes))).sorted() }
}

public enum ScripturePreference: String, Codable, CaseIterable, Sendable {
    case both, gitaOnly, ramayanaOnly
    public func allows(_ s: Scripture) -> Bool {
        switch self {
        case .both: return true
        case .gitaOnly: return s == .bhagavadGita
        case .ramayanaOnly: return s == .valmikiRamayana
        }
    }
    public var label: String {
        switch self {
        case .both: return "Both"
        case .gitaOnly: return "Bhagavad Gita only"
        case .ramayanaOnly: return "Ramayana only"
        }
    }
}
