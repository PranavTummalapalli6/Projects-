import Foundation

/// Everything personal that must survive offline and be readable by the widget:
/// the person's seed, every daily assignment, favourites.
public struct Ledger: Codable, Sendable {
    public var userSeed: String
    public var assignments: [String: DailyAssignment]   // keyed by day key
    public var favorites: [String: Date]                 // quote id -> when favourited
    public var schemaVersion: Int

    public init(userSeed: String = UUID().uuidString) {
        self.userSeed = userSeed; assignments = [:]; favorites = [:]; schemaVersion = 1
    }

    public var orderedAssignments: [DailyAssignment] { assignments.values.sorted { $0.dayKey < $1.dayKey } }
}

/// File-backed ledger in the App Group container, shared by app and widget.
/// Writes are atomic; a process lock serialises access inside one process and
/// NSFileCoordinator coordinates the app with the widget extension.
public final class LedgerStore: @unchecked Sendable {
    public let url: URL
    public let library: QuoteLibrary
    private let lock = NSLock()

    public init(url: URL, library: QuoteLibrary = .bundled) {
        self.url = url; self.library = library
    }

    /// The App Group location, or Application Support when the group is unavailable (tests, previews).
    public static func defaultURL(appGroup: String?) -> URL {
        if let appGroup, let c = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            return c.appendingPathComponent("ledger.json")
        }
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("ledger.json")
    }

    /// Loads the ledger, creating and saving a new one (with a new random seed) on first use,
    /// so every reader sees the same seed.
    public func load() -> Ledger {
        lock.lock(); defer { lock.unlock() }
        if let l = unlockedRead() { return l }
        let fresh = Ledger()
        unlockedSave(fresh)
        return unlockedRead() ?? fresh
    }

    private func unlockedLoad() -> Ledger {
        if let l = unlockedRead() { return l }
        let fresh = Ledger()
        unlockedSave(fresh)
        return fresh
    }

    private func unlockedRead() -> Ledger? {
        var result: Ledger?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in
            if let d = try? Data(contentsOf: u) { result = try? Self.decoder.decode(Ledger.self, from: d) }
        }
        return result
    }

    private func unlockedSave(_ ledger: Ledger) {
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in
            if let d = try? Self.encoder.encode(ledger) { try? d.write(to: u, options: .atomic) }
        }
    }

    /// Read-modify-write under the lock.
    @discardableResult
    public func update<T>(_ body: (inout Ledger) -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        var l = unlockedLoad()
        let r = body(&l)
        unlockedSave(l)
        return r
    }

    /// The assignment for `day`, creating and persisting it if needed. Never changes an
    /// existing assignment (so reopening, backgrounding or changing settings cannot reroll it),
    /// unless its quote no longer exists in the library (retired by a content update).
    public func assignment(for day: LocalDay, timeZone: TimeZone = .current,
                           preference: ScripturePreference, now: Date = Date()) -> DailyAssignment {
        update { ledger in
            // Never reroll a day, unless a content update retired its quote: then the day gets a
            // quote from the current library (otherwise Today would show nothing at all).
            if let existing = ledger.assignments[day.key], library.quote(id: existing.quoteID) != nil {
                return existing
            }
            let engine = AssignmentEngine(library: library, userSeed: ledger.userSeed)
            let history = ledger.orderedAssignments.filter { $0.dayKey < day.key }
            let a = engine.assignment(for: day, timeZone: timeZone, preference: preference, history: history, now: now)
            ledger.assignments[day.key] = a
            return a
        }
    }

    /// Assignments for the next `count` days starting at `day`, without persisting the future ones.
    /// Used by the widget timeline so it can roll over at midnight without the app running.
    public func projectedAssignments(from day: LocalDay, count: Int, timeZone: TimeZone = .current,
                                     preference: ScripturePreference, now: Date = Date()) -> [DailyAssignment] {
        let ledger = load()
        let engine = AssignmentEngine(library: library, userSeed: ledger.userSeed)
        var history = ledger.orderedAssignments.filter { $0.dayKey < day.key }
        var out: [DailyAssignment] = []
        for i in 0..<count {
            let d = day.adding(days: i)
            let a = ledger.assignments[d.key]
                ?? engine.assignment(for: d, timeZone: timeZone, preference: preference, history: history, now: now)
            out.append(a); history.append(a)
        }
        return out
    }

    /// Replaces one day's reveal, keeping its quote and revealed state. Only for the owner's
    /// one-off corrections from a Debug build (`-BODH_SET_TODAY_REVEAL`); days are otherwise never changed.
    public func setReveal(_ kind: RevealKind, dayKey: String) {
        update { l in
            if let a = l.assignments[dayKey] {
                l.assignments[dayKey] = DailyAssignment(dayKey: a.dayKey, quoteID: a.quoteID, reveal: kind, timeZoneID: a.timeZoneID,
                                                        contentVersion: a.contentVersion, assignedAt: a.assignedAt, revealedAt: a.revealedAt)
            }
        }
    }

    public func markRevealed(dayKey: String, at date: Date = Date()) {
        update { l in
            if var a = l.assignments[dayKey], a.revealedAt == nil { a.revealedAt = Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down)); l.assignments[dayKey] = a }
        }
    }

    public func setFavorite(_ quoteID: String, _ on: Bool, at date: Date = Date()) {
        update { l in if on { l.favorites[quoteID] = date } else { l.favorites[quoteID] = nil } }
    }

    /// Merge assignments synchronised from the server (after sign-in or reinstall).
    /// Local entries win for a day unless only the remote one is revealed.
    public func merge(remote: [DailyAssignment], favorites remoteFavorites: [String: Date] = [:], remoteSeed: String? = nil) {
        update { l in
            if let remoteSeed, l.assignments.isEmpty { l.userSeed = remoteSeed }
            for r in remote {
                if let local = l.assignments[r.dayKey] {
                    if !local.isRevealed && r.isRevealed { l.assignments[r.dayKey] = r }
                } else { l.assignments[r.dayKey] = r }
            }
            for (k, v) in remoteFavorites where l.favorites[k] == nil { l.favorites[k] = v }
        }
    }

    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]; return e }()
    static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
}
