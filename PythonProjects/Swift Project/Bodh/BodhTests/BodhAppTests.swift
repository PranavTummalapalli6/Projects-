import XCTest
import UserNotifications
import BodhKit
@testable import Bodh

@MainActor
final class RevealStateMachineTests: XCTestCase {
    func testFiresExactlyOnce() {
        let m = RevealStateMachine()
        XCTAssertFalse(m.advance(to: 0.5))
        XCTAssertTrue(m.advance(to: 0.95))
        XCTAssertFalse(m.advance(to: 1))
        XCTAssertFalse(m.beginReveal())
        XCTAssertEqual(m.phase, .revealing)
        m.finish()
        XCTAssertEqual(m.phase, .completed)
    }

    func testProgressNeverDecreases() {
        let m = RevealStateMachine()
        m.advance(to: 0.4); m.advance(to: 0.2)
        XCTAssertEqual(m.progress, 0.4, accuracy: 0.0001)
    }

    func testReleasePastSixtyPercentCompletes() {
        let m = RevealStateMachine()
        m.touchBegan(); m.advance(to: 0.65); m.touchEnded()
        XCTAssertTrue(m.didFire)
    }

    func testReleaseEarlyDoesNotComplete() {
        let m = RevealStateMachine()
        m.touchBegan(); m.advance(to: 0.3); m.touchEnded()
        XCTAssertFalse(m.didFire)
        XCTAssertEqual(m.phase, .interacting)
    }

    func testResetForReplay() {
        let m = RevealStateMachine()
        m.beginReveal(); m.reset()
        XCTAssertEqual(m.phase, .ready)
        XCTAssertFalse(m.didFire)
    }
}

final class RevealRegistryTests: XCTestCase {
    func testThirtyFiveDistinctReveals() {
        XCTAssertEqual(RevealKind.allCases.count, 37)
        XCTAssertEqual(Set(RevealKind.allCases.map(\.title)).count, 37)
        XCTAssertEqual(Set(RevealKind.allCases.map(\.rawValue)).count, 37)
        for k in RevealKind.allCases {
            XCTAssertFalse(k.prompt.isEmpty, "\(k) has no prompt")
            XCTAssertNotNil(UIImage(systemName: k.emblemSymbol), "\(k) emblem symbol missing")
        }
    }

    /// Every reveal's clip is bundled in the app (18 Dec 2026: all 37 have one).
    func testEveryClipIsBundled() {
        for (kind, spec) in RevealVideoRegistry.specs {
            XCTAssertNotNil(Bundle.main.url(forResource: spec.resource, withExtension: "mp4"), "\(kind): \(spec.resource).mp4 missing")
        }
    }

    /// Every reveal shown as a still painting has its painting bundled, and its quote area is
    /// on screen with room for the box on a small and a large phone.
    func testStillPaintingsAreBundledWithUsableQuoteAreas() {
        for (kind, spec) in RevealStillRegistry.specs {
            XCTAssertNotNil(UIImage(named: "Backdrop_\(kind.rawValue)"), "\(kind) painting missing")
            for (w, h) in [(375.0, 667.0), (440.0, 956.0)] {
                let r = spec.quoteRect(inWidth: w, height: h)
                XCTAssertGreaterThan(r.width, w * 0.4, "\(kind) quote area too narrow")
                XCTAssertGreaterThan(r.height, h * 0.15, "\(kind) quote area too short")
            }
        }
    }
}

@MainActor
final class NotificationRequestTests: XCTestCase {
    private func make(_ mode: NotificationContentMode) -> (SharedSettings, LedgerStore) {
        let suite = "test.\(UUID().uuidString)"
        let s = SharedSettings(defaults: UserDefaults(suiteName: suite)!)
        s.notificationContent = mode
        s.reminderMinutes = 7 * 60 + 30
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        return (s, LedgerStore(url: url))
    }

    func testReminderOnlyIsOneRepeatingSpoilerFreeRequest() {
        let (s, l) = make(.reminderOnly)
        let r = NotificationService.makeRequests(settings: s, ledger: l, library: .bundled, now: Date())
        XCTAssertEqual(r.count, 1)
        XCTAssertEqual(r[0].identifier, NotificationService.repeatingID)
        XCTAssertFalse(r[0].content.body.contains("“"))
        let t = r[0].trigger as? UNCalendarNotificationTrigger
        XCTAssertEqual(t?.dateComponents.hour, 7)
        XCTAssertEqual(t?.dateComponents.minute, 30)
        XCTAssertTrue(t?.repeats == true)
    }

    func testShowQuoteStaysUnderSystemLimitAndMatchesAssignments() {
        let (s, l) = make(.showQuote)
        let tz = TimeZone(identifier: "Asia/Kolkata")!
        // A fixed time before the 7:30 reminder, so the first request is today's (with Date() the
        // test failed whenever it ran after 7:30 in India: the first request was tomorrow's,
        // checked against an empty history).
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 6))!
        let r = NotificationService.makeRequests(settings: s, ledger: l, library: .bundled, now: now, timeZone: tz)
        XCTAssertLessThanOrEqual(r.count, 64)
        XCTAssertGreaterThanOrEqual(r.count, 29)
        XCTAssertEqual(Set(r.map(\.identifier)).count, r.count)
        // The notification for a day carries exactly the quote the app will assign that day.
        let first = r[0]
        let key = String(first.identifier.dropFirst(NotificationService.dayPrefix.count))
        let a = l.assignment(for: LocalDay(key: key)!, timeZone: tz, preference: s.scripturePreference, now: now)
        let q = QuoteLibrary.bundled.quote(id: a.quoteID)!
        XCTAssertTrue(first.content.body.contains(q.shortText))
    }
}

final class SocialDecodingTests: XCTestCase {
    func testFeedDecodesAndToleratesUnknownReveal() throws {
        let json = """
        [{"friend_id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","display_name":"Asha","day_key":"2026-12-12",
          "quote_id":"BG-02-047","reveal":"bloomingLotus","revealed_at":"2026-12-12T08:01:02.123456+00:00",
          "reactions":{"🙏":2},"my_reaction":null},
         {"friend_id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","display_name":"Ravi","day_key":"2026-12-12",
          "quote_id":null,"reveal":"someFutureReveal","revealed_at":null,"reactions":null,"my_reaction":null}]
        """
        let items = try SupabaseBackend.decoder.decode([FeedItem].self, from: Data(json.utf8))
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].reveal, .bloomingLotus)
        XCTAssertEqual(items[0].reactions["🙏"], 2)
        XCTAssertNotNil(items[0].revealedAt)
        XCTAssertNil(items[1].reveal)
        XCTAssertEqual(items[1].reactions, [:])
    }

    func testErrorMapping() {
        XCTAssertEqual(SupabaseBackend.error(from: Data(#"{"message":"bodh: rate_limited"}"#.utf8), status: 400), .rateLimited)
        XCTAssertEqual(SupabaseBackend.error(from: Data(#"{"message":"bodh: invalid_code"}"#.utf8), status: 400), .invalidCode)
        XCTAssertEqual(SupabaseBackend.error(from: Data(#"{"message":"bodh: You can't add yourself."}"#.utf8), status: 400),
                       .server("You can't add yourself."))
        if case .server(let m) = SupabaseBackend.error(from: Data(#"{"message":"relation x does not exist"}"#.utf8), status: 500) {
            XCTAssertFalse(m.contains("relation"), "internal errors must not leak")
        } else { XCTFail() }
    }

    func testNonceHashIsHexSHA256() {
        let h = SocialService.sha256("abc")
        XCTAssertEqual(h, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(SocialService.randomNonce().count, 32)
    }
}
