import XCTest
@testable import PickleCore

final class PlayerSlotPlannerTests: XCTestCase {
    func c(_ name: String, friend: Bool = false, nearby: Bool = false, seen: Double? = nil) -> PlayerCandidate {
        PlayerCandidate(userID: UUID(), displayName: name, isFriend: friend, nearby: nearby, lastSeenMinutes: seen)
    }

    func testDoublesFillsThreeClosestInPriorityOrder() {
        let slots = PlayerSlotPlanner.plan(format: .doubles, candidates: [
            c("CheckedIn", seen: 5), c("NearbyStranger", nearby: true), c("FriendHere", friend: true, seen: 10),
            c("NearbyFriend", friend: true, nearby: true), c("OldCheckIn", seen: 40)])
        XCTAssertEqual(slots.map(\.label), ["You", "NearbyFriend", "NearbyStranger", "FriendHere"])
        XCTAssertTrue(PlayerSlotPlanner.hasAlternatives(format: .doubles, challenge: nil,
                      candidates: [c("a"), c("b"), c("c"), c("d")]))
    }

    func testChallengedFriendGoesToOpposingTeamAndNearbyFillsTheRest() {
        let friend = c("Rival", friend: true)
        let slots = PlayerSlotPlanner.plan(format: .doubles, challenge: friend,
                                           candidates: [friend, c("Near1", nearby: true), c("Near2", nearby: true)])
        XCTAssertEqual(slots.map(\.label), ["You", "Near1", "Rival", "Near2"])
        XCTAssertEqual(PlayerSlotPlanner.team(ofSlot: 2, format: .doubles), "b")
        let singles = PlayerSlotPlanner.plan(format: .singles, challenge: friend, candidates: [])
        XCTAssertEqual(singles.map(\.label), ["You", "Rival"])
    }

    func testNobodyDetectedFallsBackToGuests() {
        XCTAssertEqual(PlayerSlotPlanner.plan(format: .doubles, candidates: []).map(\.label), ["You", "Guest 2", "Guest 3", "Guest 4"])
        XCTAssertEqual(PlayerSlotPlanner.plan(format: .singles, candidates: []).map(\.label), ["You", "Guest 2"])
    }

    func testRatingBands() {
        XCTAssertEqual(RatingDisplay.band(forRating: 1000), .b25_30)
        XCTAssertEqual(RatingDisplay.band(forRating: 1142), .b30_35)
        XCTAssertEqual(RatingDisplay.band(forRating: 1600), .b45plus)
        XCTAssertEqual(RatingDisplay.band(forRating: 700), .beginner)
    }

    func testPartnerInviteSitsOnMyTeamInDoublesAndOpposesInSingles() {
        let friend = PlayerCandidate(userID: UUID(), displayName: "Jordan", isFriend: true, nearby: false)
        let near = PlayerCandidate(userID: UUID(), displayName: "Sam", isFriend: false, nearby: true)
        let doubles = PlayerSlotPlanner.plan(format: .doubles, friend: friend, role: .partner, candidates: [near, friend])
        XCTAssertEqual(doubles[1], .player(friend))
        XCTAssertEqual(PlayerSlotPlanner.team(ofSlot: 1, format: .doubles), "a")
        XCTAssertEqual(doubles[2], .player(near), "nearby players fill the opposing team")
        XCTAssertEqual(doubles[3], .guest("Guest 4"))
        let singles = PlayerSlotPlanner.plan(format: .singles, friend: friend, role: .partner, candidates: [near])
        XCTAssertEqual(singles, [.me, .player(friend)])
        XCTAssertEqual(FriendRole.partner.effective(for: .singles), .opponent)
    }
}
