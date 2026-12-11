import Foundation
import PickleCore

/// Accounts, friends, games and the court board. Social writes require a Sign in with Apple account.
protocol SocialRepository: Sendable {
    func myProfile() async throws -> SocialProfile
    func updateSocialProfile(displayName: String?, discoverable: Bool?, shareHours: Bool?) async throws -> StatusResult
    func createMergeTicket() async throws -> String?
    func redeemMergeTicket(_ ticket: String) async throws -> StatusResult
    func deleteAccount() async throws
    /// Revokes the Sign in with Apple token server-side (App Store guideline 5.1.1(v)). Returns the server status.
    func revokeApple(authorizationCode: String) async throws -> String
    func sendFriendRequest(code: String?, userID: UUID?) async throws -> StatusResult
    func respondFriendRequest(_ requestID: UUID, accept: Bool) async throws
    func removeFriend(_ userID: UUID) async throws
    func block(_ userID: UUID) async throws
    func listFriends() async throws -> FriendsList
    func courtPlayers(facilityID: UUID, nearbyIDs: [UUID]) async throws -> [PlayerCandidate]
    func createGame(facilityID: UUID?, format: GameFormat, slots: [PlayerSlot], isChallenge: Bool, startedAt: Date) async throws -> UUID
    func finishGame(_ id: UUID, scoreA: Int, scoreB: Int, endedAt: Date) async throws -> String
    func confirmGame(_ id: UUID, agree: Bool) async throws -> String
    func myGames() async throws -> [GameSummary]
    func postMessage(facilityID: UUID, body: String) async throws -> StatusResult
    func listPosts(facilityID: UUID, friendsOnly: Bool) async throws -> [CourtPost]
    func reportPost(_ id: UUID, reason: String?) async throws
    func deletePost(_ id: UUID) async throws
    // Friend messages
    func sendDirectMessage(to friendID: UUID, body: String) async throws -> StatusResult
    func listConversations() async throws -> [Conversation]
    func listDirectMessages(with friendID: UUID) async throws -> [DirectMessage]
    func unreadMessageCount() async throws -> Int
    func reportDirectMessage(_ id: UUID) async throws
}

func slotParams(_ slots: [PlayerSlot], myID: UUID) -> JSONValue {
    .array(slots.map { slot in
        switch slot {
        case .me: .object(["user_id": .string(myID.uuidString.lowercased())])
        case .player(let c): .object(["user_id": .string(c.userID.uuidString.lowercased())])
        case .guest(let name): .object(["guest_name": .string(name)])
        }
    })
}

struct SupabaseSocialRepository: SocialRepository {
    let client: SupabaseClient

    func myProfile() async throws -> SocialProfile { try await client.rpc("my_profile", requiresUser: true) }

    func updateSocialProfile(displayName: String?, discoverable: Bool?, shareHours: Bool?) async throws -> StatusResult {
        try await client.rpc("update_social_profile", ["p_display_name": .of(displayName), "p_discoverable": .of(discoverable),
                                                       "p_share_hours": .of(shareHours)], requiresUser: true)
    }

    func createMergeTicket() async throws -> String? {
        guard await client.currentUserID != nil else { return nil }
        return try await client.rpc("create_merge_ticket", requiresUser: true)
    }

    func redeemMergeTicket(_ ticket: String) async throws -> StatusResult {
        try await client.rpc("redeem_merge_ticket", ["p_ticket": .string(ticket)], requiresUser: true)
    }

    func revokeApple(authorizationCode: String) async throws -> String {
        let r: StatusResult = try await client.invokeFunction("apple-revoke", body: ["authorization_code": .string(authorizationCode)],
                                                              requiresUser: true)
        return r.status ?? "unknown"
    }

    func deleteAccount() async throws {
        let _: StatusResult = try await client.rpc("delete_my_account", requiresUser: true)
        await client.signOut()
    }

    func sendFriendRequest(code: String?, userID: UUID?) async throws -> StatusResult {
        try await client.rpc("send_friend_request", ["p_friend_code": .of(code), "p_user_id": .of(userID)], requiresUser: true)
    }

    func respondFriendRequest(_ requestID: UUID, accept: Bool) async throws {
        let _: StatusResult = try await client.rpc("respond_friend_request", ["p_request_id": .of(requestID), "p_accept": .bool(accept)], requiresUser: true)
    }

    func removeFriend(_ userID: UUID) async throws {
        let _: StatusResult = try await client.rpc("remove_friend", ["p_user_id": .of(userID)], requiresUser: true)
    }

    func block(_ userID: UUID) async throws {
        let _: StatusResult = try await client.rpc("block_user", ["p_user_id": .of(userID)], requiresUser: true)
    }

    func listFriends() async throws -> FriendsList { try await client.rpc("list_friends", requiresUser: true) }

    func courtPlayers(facilityID: UUID, nearbyIDs: [UUID]) async throws -> [PlayerCandidate] {
        let list: [CourtPlayerDTO] = try await client.rpc("court_players", [
            "p_facility_id": .of(facilityID), "p_nearby_ids": .array(nearbyIDs.map { .string($0.uuidString.lowercased()) }),
        ], requiresUser: true)
        return list.map(\.candidate)
    }

    func createGame(facilityID: UUID?, format: GameFormat, slots: [PlayerSlot], isChallenge: Bool, startedAt: Date) async throws -> UUID {
        guard let me = await client.currentUserID else { throw APIError.unauthorized }
        let r: StatusResult = try await client.rpc("create_game", [
            "p_facility_id": .of(facilityID), "p_format": .string(format.rawValue), "p_players": slotParams(slots, myID: me),
            "p_is_challenge": .bool(isChallenge), "p_started_at": .of(startedAt),
        ], requiresUser: true)
        guard let id = r.gameId else { throw APIError.invalidInput(r.status == "rate_limited" ? "You've logged a lot of games today." : "Couldn't start the game.") }
        return id
    }

    func finishGame(_ id: UUID, scoreA: Int, scoreB: Int, endedAt: Date) async throws -> String {
        let r: StatusResult = try await client.rpc("finish_game", ["p_game_id": .of(id), "p_score_a": .int(scoreA),
                                                                  "p_score_b": .int(scoreB), "p_ended_at": .of(endedAt)], requiresUser: true)
        return r.status ?? "unknown"
    }

    func confirmGame(_ id: UUID, agree: Bool) async throws -> String {
        let r: StatusResult = try await client.rpc("confirm_game", ["p_game_id": .of(id), "p_agree": .bool(agree)], requiresUser: true)
        return r.status ?? "unknown"
    }

    func myGames() async throws -> [GameSummary] { try await client.rpc("my_games", ["p_limit": .int(100)], requiresUser: true) }

    func postMessage(facilityID: UUID, body: String) async throws -> StatusResult {
        try await client.rpc("post_message", ["p_facility_id": .of(facilityID), "p_body": .string(body)], requiresUser: true)
    }

    func listPosts(facilityID: UUID, friendsOnly: Bool) async throws -> [CourtPost] {
        try await client.rpc("list_posts", ["p_facility_id": .of(facilityID), "p_friends_only": .bool(friendsOnly)])
    }

    func reportPost(_ id: UUID, reason: String?) async throws {
        let _: StatusResult = try await client.rpc("report_post", ["p_post_id": .of(id), "p_reason": .of(reason)], requiresUser: true)
    }

    func deletePost(_ id: UUID) async throws {
        let _: StatusResult = try await client.rpc("delete_post", ["p_post_id": .of(id)], requiresUser: true)
    }

    func sendDirectMessage(to friendID: UUID, body: String) async throws -> StatusResult {
        try await client.rpc("send_direct_message", ["p_to": .of(friendID), "p_body": .string(body)], requiresUser: true)
    }

    func listConversations() async throws -> [Conversation] {
        try await client.rpc("list_conversations", requiresUser: true)
    }

    func listDirectMessages(with friendID: UUID) async throws -> [DirectMessage] {
        try await client.rpc("list_direct_messages", ["p_friend": .of(friendID), "p_limit": .int(100)], requiresUser: true)
    }

    func unreadMessageCount() async throws -> Int {
        try await client.rpc("unread_message_count", requiresUser: true)
    }

    func reportDirectMessage(_ id: UUID) async throws {
        let _: StatusResult = try await client.rpc("report_direct_message", ["p_message_id": .of(id)], requiresUser: true)
    }
}
