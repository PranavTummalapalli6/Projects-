import XCTest
@testable import BodhKit

final class AssignmentTests: XCTestCase {
    let lib = QuoteLibrary.bundled
    let tz = TimeZone(identifier: "America/Los_Angeles")!

    private func tempStore() -> LedgerStore {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ledger-\(UUID().uuidString).json")
        return LedgerStore(url: url, library: lib)
    }

    func testStableHashIsProcessIndependent() {
        // Known FNV-1a 64 value for "a".
        XCTAssertEqual(StableHash.fnv1a("a"), 0xaf63dc4c8601ec8c)
        XCTAssertEqual([1,2,3,4,5].stableShuffled(seed: 42), [1,2,3,4,5].stableShuffled(seed: 42))
    }

    func testSameDayReturnsSameAssignmentEveryTime() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 1, day: 5)
        let a = store.assignment(for: day, timeZone: tz, preference: .both)
        for _ in 0..<5 { XCTAssertEqual(store.assignment(for: day, timeZone: tz, preference: .both), a) }
        // A reloaded store (app relaunch) gives the same answer.
        let reopened = LedgerStore(url: store.url, library: lib)
        XCTAssertEqual(reopened.assignment(for: day, timeZone: tz, preference: .both), a)
    }

    func testDifferentPeopleGetDifferentQuotesAndRevealsOnTheSameDay() {
        let day = LocalDay(year: 2027, month: 3, day: 1)
        var quotes = Set<String>(), reveals = Set<RevealKind>()
        for _ in 0..<40 {
            let e = AssignmentEngine(library: lib, userSeed: UUID().uuidString)
            let a = e.assignment(for: day, timeZone: tz, preference: .both, history: [], now: Date())
            quotes.insert(a.quoteID); reveals.insert(a.reveal)
        }
        XCTAssertGreaterThan(quotes.count, 25, "40 people should mostly get different quotes")
        XCTAssertGreaterThan(reveals.count, 12, "40 people should get a spread of reveals")
    }

    func testNoRepeatUntilPoolExhaustedAndNoConsecutiveRevealRepeat() {
        let store = tempStore()
        var day = LocalDay(year: 2027, month: 1, day: 1)
        let n = lib.quotes.count
        var seen = Set<String>(); var lastReveal: RevealKind?
        for _ in 0..<n {
            let a = store.assignment(for: day, timeZone: tz, preference: .both)
            XCTAssertFalse(seen.contains(a.quoteID), "repeated \(a.quoteID) before the pool was used up")
            seen.insert(a.quoteID)
            XCTAssertNotEqual(a.reveal, lastReveal); lastReveal = a.reveal
            day = day.adding(days: 1)
        }
        XCTAssertEqual(seen.count, n)
        // The next cycle starts and does not repeat the last quote immediately.
        let last = store.load().orderedAssignments.last!.quoteID
        XCTAssertNotEqual(store.assignment(for: day, timeZone: tz, preference: .both).quoteID, last)
    }

    func testAllRevealsUsedInEachBag() {
        let e = AssignmentEngine(library: lib, userSeed: "seed-x")
        var history: [DailyAssignment] = []
        var day = LocalDay(year: 2027, month: 2, day: 1)
        for _ in 0..<RevealKind.allCases.count {
            history.append(e.assignment(for: day, timeZone: tz, preference: .both, history: history, now: Date()))
            day = day.adding(days: 1)
        }
        XCTAssertEqual(Set(history.map(\.reveal)).count, RevealKind.allCases.count)
    }

    func testPreferenceChangeDoesNotRerollToday() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 4, day: 10)
        let a = store.assignment(for: day, timeZone: tz, preference: .both)
        let wanted: ScripturePreference = lib.quote(id: a.quoteID)!.scripture == .bhagavadGita ? .ramayanaOnly : .gitaOnly
        XCTAssertEqual(store.assignment(for: day, timeZone: tz, preference: wanted), a, "today must not change")
        let tomorrow = store.assignment(for: day.adding(days: 1), timeZone: tz, preference: wanted)
        XCTAssertTrue(wanted.allows(lib.quote(id: tomorrow.quoteID)!.scripture), "future days follow the new preference")
    }

    func testLocalDayAcrossDSTAndTimeZones() {
        // US DST starts 14 March 2027 at 02:00 in Los Angeles: the day still counts once.
        let d = LocalDay(year: 2027, month: 3, day: 13)
        XCTAssertEqual(d.adding(days: 1).key, "2027-03-14")
        XCTAssertEqual(d.adding(days: 2).key, "2027-03-15")
        XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 31).adding(days: 1).key, "2027-01-01")
        // The same instant is a different local day in Kolkata and Los Angeles.
        let instant = ISO8601DateFormatter().date(from: "2027-01-01T20:00:00Z")!
        XCTAssertEqual(LocalDay(date: instant, timeZone: tz).key, "2027-01-01")
        XCTAssertEqual(LocalDay(date: instant, timeZone: TimeZone(identifier: "Asia/Kolkata")!).key, "2027-01-02")
        // Midnight start is 23 or 25 hours from the neighbouring day on DST days, never skipped.
        let s14 = LocalDay(year: 2027, month: 3, day: 14).startDate(in: tz)
        let s15 = LocalDay(year: 2027, month: 3, day: 15).startDate(in: tz)
        XCTAssertEqual(s15.timeIntervalSince(s14), 23 * 3600)
    }

    func testHistoryIsPreservedWhenDatasetChanges() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 5, day: 1)
        _ = store.assignment(for: day, timeZone: tz, preference: .both)
        store.markRevealed(dayKey: day.key)
        // Simulate a content update that removed every quote except one.
        let ds = QuoteDataset(contentVersion: "next", quotes: [lib.quotes[0]])
        let newStore = LedgerStore(url: store.url, library: QuoteLibrary(dataset: ds))
        let past = LocalDay(year: 2027, month: 4, day: 30)
        _ = store.assignment(for: past, timeZone: tz, preference: .both)
        store.markRevealed(dayKey: past.key)
        let newStore2 = LedgerStore(url: store.url, library: QuoteLibrary(dataset: ds))
        // Days are kept in the history even if their quote was retired.
        XCTAssertEqual(newStore2.load().assignments.count, 2)
        // A day whose quote was retired gets a quote from the current library, so Today is never empty.
        let today = newStore2.assignment(for: day, timeZone: tz, preference: .both)
        XCTAssertEqual(today.quoteID, lib.quotes[0].id)
        XCTAssertNotNil(newStore2.library.quote(id: today.quoteID))
        _ = newStore
    }

    func testProjectionMatchesWhatTheAppWillAssign() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 6, day: 1)
        let projected = store.projectedAssignments(from: day, count: 3, timeZone: tz, preference: .both)
        XCTAssertEqual(store.load().assignments.count, 0, "projection must not persist")
        for (i, p) in projected.enumerated() {
            let real = store.assignment(for: day.adding(days: i), timeZone: tz, preference: .both)
            XCTAssertEqual(real.quoteID, p.quoteID); XCTAssertEqual(real.reveal, p.reveal)
        }
    }

    func testRevealCompletionPersistsAndFavorites() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 7, day: 7)
        let a = store.assignment(for: day, timeZone: tz, preference: .both)
        store.markRevealed(dayKey: day.key, at: Date(timeIntervalSince1970: 1000))
        store.markRevealed(dayKey: day.key, at: Date(timeIntervalSince1970: 2000))
        XCTAssertEqual(store.load().assignments[day.key]?.revealedAt, Date(timeIntervalSince1970: 1000), "first reveal wins")
        store.setFavorite(a.quoteID, true)
        XCTAssertNotNil(store.load().favorites[a.quoteID])
        store.setFavorite(a.quoteID, false)
        XCTAssertNil(store.load().favorites[a.quoteID])
    }

    func testMergeKeepsLocalAndTakesRemoteReveals() {
        let store = tempStore()
        let day = LocalDay(year: 2027, month: 8, day: 1)
        let local = store.assignment(for: day, timeZone: tz, preference: .both)
        var remote = DailyAssignment(dayKey: day.key, quoteID: "BG-02-047", reveal: .monsoon, timeZoneID: "UTC", contentVersion: "x", assignedAt: Date())
        store.merge(remote: [remote])
        XCTAssertEqual(store.load().assignments[day.key]?.quoteID, local.quoteID, "unrevealed remote never overrides local")
        remote.revealedAt = Date()
        store.merge(remote: [remote, DailyAssignment(dayKey: "2027-07-30", quoteID: "BG-02-014", reveal: .rangoli, timeZoneID: "UTC", contentVersion: "x", assignedAt: Date(), revealedAt: Date())])
        XCTAssertEqual(store.load().assignments[day.key]?.quoteID, "BG-02-047")
        XCTAssertEqual(store.load().assignments.count, 2)
    }

    func testRevealCatalogHas35DistinctKinds() {
        XCTAssertEqual(RevealKind.allCases.count, 35)
        XCTAssertEqual(Set(RevealKind.allCases.map(\.title)).count, 35)
        XCTAssertEqual(Set(RevealKind.allCases.map(\.prompt)).count, 35)
        // The first 24 keep their order and raw values (they are persisted and sent to the server).
        XCTAssertEqual(RevealKind.allCases[23], .indianKite)
        // Every tilt reveal says how to do it by touch.
        for k in RevealKind.allCases where k.interaction.usesDeviceMotion { XCTAssertTrue(k.prompt.contains("drag"), k.rawValue) }
    }

    // MARK: Owner's rules, 14 Dec 2026

    /// Each date is locked once assigned; reveals and quotes do not repeat until every one has had a
    /// day, cycle after cycle, starting from 14 Dec 2026.
    func testFromTodayEveryRevealAndQuoteWaitsForItsWholeCycle() {
        let store = tempStore()
        var day = LocalDay(key: AssignmentEngine.cycleStartKey)!
        let kinds = RevealKind.allCases.count
        var revealsThisBag = Set<RevealKind>(), quotes = Set<String>(), last: RevealKind?
        for i in 0..<(kinds * 3) {
            let a = store.assignment(for: day, timeZone: tz, preference: .both)
            if i % kinds == 0 { revealsThisBag = [] }
            XCTAssertTrue(revealsThisBag.insert(a.reveal).inserted, "\(a.reveal) came back on \(day.key) before every reveal had a day")
            XCTAssertNotEqual(a.reveal, last, "same reveal two days running on \(day.key)"); last = a.reveal
            XCTAssertTrue(quotes.insert(a.quoteID).inserted, "\(a.quoteID) repeated on \(day.key)")
            day = day.adding(days: 1)
        }
    }

    /// Days before 14 Dec 2026 (the owner's test days) do not use up quotes or reveals.
    func testDaysBeforeTheStartDoNotCount() {
        let start = LocalDay(key: AssignmentEngine.cycleStartKey)!
        let e = AssignmentEngine(library: lib, userSeed: "owner")
        let old = (1...2).map { i in
            DailyAssignment(dayKey: start.adding(days: -i).key, quoteID: lib.quotes[i].id, reveal: RevealKind.allCases[i],
                            timeZoneID: "UTC", contentVersion: "x", assignedAt: Date(), revealedAt: Date())
        }.reversed()
        let withOld = e.assignment(for: start, timeZone: tz, preference: .both, history: Array(old), now: Date(timeIntervalSince1970: 0))
        let fresh = e.assignment(for: start, timeZone: tz, preference: .both, history: [], now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(withOld.reveal, fresh.reveal)
        XCTAssertEqual(withOld.quoteID, fresh.quoteID)
    }

    /// The owner's one-off correction changes only the reveal; the date stays locked after it.
    func testSetRevealKeepsTheQuoteAndLocksTheDay() {
        let store = tempStore()
        let day = LocalDay(key: AssignmentEngine.cycleStartKey)!
        let a = store.assignment(for: day, timeZone: tz, preference: .both)
        store.markRevealed(dayKey: day.key)
        store.setReveal(.pichwaiCow, dayKey: day.key)
        let b = LedgerStore(url: store.url, library: lib).assignment(for: day, timeZone: tz, preference: .gitaOnly)
        XCTAssertEqual(b.reveal, .pichwaiCow)
        XCTAssertEqual(b.quoteID, a.quoteID)
        XCTAssertNotNil(b.revealedAt)
        // Tomorrow is a different reveal, and the cow waits for the rest of its cycle.
        let next = store.assignment(for: day.adding(days: 1), timeZone: tz, preference: .both)
        XCTAssertNotEqual(next.reveal, .pichwaiCow)
    }
}
