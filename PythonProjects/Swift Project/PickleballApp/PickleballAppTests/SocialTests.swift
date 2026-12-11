import XCTest
import PickleCore
@testable import PickleballApp

final class SocialFlowTests: XCTestCase {
    func testFriendCodeParsing() {
        XCTAssertEqual(FriendsView.parseCode("dinksy://friend/abcd2345"), "ABCD2345")
        XCTAssertEqual(FriendsView.parseCode("  ABCD2345 "), "ABCD2345")
        XCTAssertNil(FriendsView.parseCode("https://evil.example/ABCD2345"))
        XCTAssertNil(FriendsView.parseCode("SHORT"))
    }

    func testSocialRequiresSignInThenGameRoundTrip() async throws {
        let social = DemoSocial()
        do { _ = try await social.listFriends(); XCTFail("must require sign-in") } catch {}
        await social.signIn(name: "Pat")
        let candidates = try await social.courtPlayers(facilityID: UUID(), nearbyIDs: [])
        let slots = PlayerSlotPlanner.plan(format: .doubles, candidates: candidates)
        XCTAssertEqual(slots.count, 4)
        XCTAssertEqual(slots[0], .me)
        let id = try await social.createGame(facilityID: nil, format: .doubles, slots: slots, isChallenge: false, startedAt: Date().addingTimeInterval(-1800))
        let status = try await social.finishGame(id, scoreA: 11, scoreB: 8, endedAt: Date())
        XCTAssertEqual(status, "pending", "registered opponents must confirm")
        let games = try await social.myGames()
        let game = try XCTUnwrap(games.first)
        XCTAssertEqual(game.didWin, true)
        XCTAssertEqual(game.durationMinutes, 30)
    }

    func testBoardMasksAndBlocksWithMute() async throws {
        let social = DemoSocial()
        await social.signIn(name: "Pat")
        let facility = UUID()
        var r = try await social.postMessage(facilityID: facility, body: "that was fucking great")
        XCTAssertEqual(r.status, "masked")
        XCTAssertEqual(r.text, "that was ******* great")
        r = try await social.postMessage(facilityID: facility, body: "you r3tard")
        XCTAssertEqual(r.status, "blocked")
        XCTAssertNotNil(r.mutedUntil)
        r = try await social.postMessage(facilityID: facility, body: "sorry")
        XCTAssertEqual(r.status, "muted")
    }
}

final class PlayTimeFormatTests: XCTestCase {
    /// Regression: the travel formatter floors at "1 min", which showed "1 min this week" with no games.
    func testPlayTimeShowsZero() {
        XCTAssertEqual(Format.playTime(0), "0 min")
        XCTAssertEqual(Format.playTime(45), "45 min")
        XCTAssertEqual(Format.playTime(90), "1 hr 30 min")
        XCTAssertEqual(Format.playTime(120), "2 hr")
    }
}

final class DirectMessageTests: XCTestCase {
    private let jordan = UUID(uuidString: "00000000-0000-4000-8000-0000000f0001")!

    func testFriendMessagesFollowTheSameRulesAsCourtBoards() async throws {
        let social = DemoSocial()
        do { _ = try await social.listConversations(); XCTFail("must require sign-in") } catch {}
        await social.signIn(name: "Pat")
        let unreadBefore = try await social.unreadMessageCount()
        XCTAssertEqual(unreadBefore, 1, "demo friend sent one message")
        let opened = try await social.listDirectMessages(with: jordan)
        XCTAssertEqual(opened.count, 1)
        let unreadAfter = try await social.unreadMessageCount()
        XCTAssertEqual(unreadAfter, 0, "opening the chat marks it read")

        var r = try await social.sendDirectMessage(to: jordan, body: "see you at 6")
        XCTAssertEqual(r.status, "sent")
        r = try await social.sendDirectMessage(to: jordan, body: "that was a fucking great rally")
        XCTAssertEqual(r.status, "masked")
        XCTAssertEqual(r.text, "that was a ******* great rally")
        r = try await social.sendDirectMessage(to: UUID(), body: "hi stranger")
        XCTAssertEqual(r.status, "not_friends")
        r = try await social.sendDirectMessage(to: jordan, body: "you r3tard")
        XCTAssertEqual(r.status, "blocked")
        r = try await social.sendDirectMessage(to: jordan, body: "sorry")
        XCTAssertEqual(r.status, "muted")

        let convo = try await social.listConversations()
        XCTAssertEqual(convo.first?.displayName, "Jordan")
        XCTAssertEqual(convo.first?.lastBody, "that was a ******* great rally")
        XCTAssertEqual(convo.first?.lastFromMe, true)
        try await social.block(jordan)
        let afterBlock = try await social.listConversations()
        XCTAssertTrue(afterBlock.isEmpty, "blocking ends the chat")
    }
}
