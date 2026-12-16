import Foundation

/// One person's quote and reveal for one local day. Persisted forever once made.
public struct DailyAssignment: Codable, Hashable, Sendable, Identifiable {
    public var id: String { dayKey }
    public let dayKey: String
    public let quoteID: String
    public let reveal: RevealKind
    public let timeZoneID: String
    public let contentVersion: String
    public let assignedAt: Date
    public var revealedAt: Date?

    public var day: LocalDay { LocalDay(key: dayKey)! }
    public var isRevealed: Bool { revealedAt != nil }

    public init(dayKey: String, quoteID: String, reveal: RevealKind, timeZoneID: String,
                contentVersion: String, assignedAt: Date, revealedAt: Date? = nil) {
        self.dayKey = dayKey; self.quoteID = quoteID; self.reveal = reveal; self.timeZoneID = timeZoneID
        self.contentVersion = contentVersion; self.assignedAt = assignedAt; self.revealedAt = revealedAt
    }
}

/// Picks each day's quote and reveal for one person.
///
/// Deterministic: the result depends only on the person's random seed, the history of
/// earlier assignments, the scripture preference and the quote pool — never on
/// process-randomised hashing or wall-clock entropy. Different people have different
/// seeds, so on any given day people generally receive different quotes and reveals.
///
/// Every day is locked once assigned (the ledger never rerolls a date). Quotes: each "cycle" is a
/// seeded permutation of the eligible pool; a quote is not repeated until every eligible quote has
/// been used once. Reveals: a seeded shuffle bag of all the kinds, so a reveal does not come back
/// until every reveal has had its day, and never the same kind two days running.
/// Both cycles count only days from `cycleStartKey` on (the owner's rule, 14 Dec 2026: "start this
/// from today"); earlier test days are kept in the history but do not use up quotes or reveals.
public struct AssignmentEngine: Sendable {
    public let library: QuoteLibrary
    public let userSeed: String

    /// First day counted by the no-repeat cycles. Never change it: that would reshuffle future days.
    public static let cycleStartKey = "2026-12-14"

    public init(library: QuoteLibrary, userSeed: String) {
        self.library = library; self.userSeed = userSeed
    }

    /// `history` must be the earlier assignments in day order (oldest first).
    public func assignment(for day: LocalDay, timeZone: TimeZone, preference: ScripturePreference,
                           history allHistory: [DailyAssignment], now: Date) -> DailyAssignment {
        let history = allHistory.filter { $0.dayKey >= Self.cycleStartKey }
        let quoteID = chooseQuote(preference: preference, history: history)
        let reveal = chooseReveal(history: history)
        return DailyAssignment(dayKey: day.key, quoteID: quoteID, reveal: reveal, timeZoneID: timeZone.identifier,
                               contentVersion: library.contentVersion,
                               assignedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)))
    }

    func chooseQuote(preference: ScripturePreference, history: [DailyAssignment]) -> String {
        var pool = library.pool(for: preference)
        if pool.isEmpty { pool = library.quotes }
        precondition(!pool.isEmpty, "Quote library is empty")
        let poolIDs = Set(pool.map(\.id))
        let inPool = history.map(\.quoteID).filter { poolIDs.contains($0) }
        let cycle = inPool.count / pool.count
        let usedThisCycle = Set(inPool.suffix(inPool.count % pool.count))
        let order = pool.map(\.id).stableShuffled(seed: StableHash.combine(userSeed, "quotes", preference.rawValue, String(cycle)))
        let last = history.last?.quoteID
        var candidates = order.filter { !usedThisCycle.contains($0) && $0 != last }
        if candidates.isEmpty { candidates = order.filter { $0 != last } }
        if candidates.isEmpty { candidates = order }

        // Light balance: avoid three days running from the same scripture when there is a choice.
        let recent = history.suffix(2).compactMap { library.quote(id: $0.quoteID)?.scripture }
        if recent.count == 2, recent[0] == recent[1],
           let alternative = candidates.first(where: { library.quote(id: $0)?.scripture != recent[0] }) {
            return alternative
        }
        return candidates[0]
    }

    func chooseReveal(history: [DailyAssignment]) -> RevealKind {
        let all = RevealKind.allCases
        let bag = history.count / all.count
        let usedInBag = Set(history.suffix(history.count % all.count).map(\.reveal))
        let order = all.stableShuffled(seed: StableHash.combine(userSeed, "reveals", String(bag)))
        let last = history.last?.reveal
        return order.first { !usedInBag.contains($0) && $0 != last }
            ?? order.first { $0 != last }
            ?? order[0]
    }
}
