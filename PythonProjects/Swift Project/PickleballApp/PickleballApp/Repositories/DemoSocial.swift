import Foundation
import PickleCore

/// Offline social backend for demo mode and UI tests: fictional players, in-memory games, posts and the same
/// text validation behaviour as the server (masking, block + 1-hour mute) on a small built-in list.
actor DemoSocial: SocialRepository {
    private let me = UUID(uuidString: "00000000-0000-4000-8000-00000000d1a5")!
    private(set) var signedIn = false
    private var profile = SocialProfile(displayName: nil, friendCode: "DINK4ME2", rating: nil, ratedGames: 0, skillBand: nil,
                                        discoverable: true, shareHours: true, isAnonymous: true, mutedUntil: nil)
    private var friends: [Friend] = [
        Friend(userId: UUID(uuidString: "00000000-0000-4000-8000-0000000f0001")!, displayName: "Jordan", rating: 1180, skillBand: .b35_40, weeklyMinutes: 240, gamesThisWeek: 6),
        Friend(userId: UUID(uuidString: "00000000-0000-4000-8000-0000000f0002")!, displayName: "Riley", rating: 1060, skillBand: .b30_35, weeklyMinutes: 95, gamesThisWeek: 2),
    ]
    private var incoming: [FriendRequest] = [
        FriendRequest(requestId: UUID(), userId: UUID(uuidString: "00000000-0000-4000-8000-0000000f0003")!, displayName: "Casey"),
    ]
    private var blocked: Set<UUID> = []
    private var games: [GameSummary] = []
    private var posts: [UUID: [CourtPost]] = [:]
    private var mutedUntil: Date?
    /// Friend messages, keyed by friend id, oldest first.
    private var dms: [UUID: [DirectMessage]] = [
        UUID(uuidString: "00000000-0000-4000-8000-0000000f0001")!: [
            DirectMessage(id: UUID(), body: "Courts at Laurel Creek around 6?", createdAt: Date().addingTimeInterval(-900), isMine: false, read: false),
        ],
    ]

    // Tiny demo lists; the real server list is supabase/migrations/…_blocked_terms.sql.
    private let maskWords: Set<String> = ["fuck", "fucking", "shit", "bitch", "asshole", "damn"]
    private let blockWords: Set<String> = ["retard", "faggot", "kys"]

    func signIn(name: String?) {
        signedIn = true
        profile.isAnonymous = false
        if let name, !name.isEmpty { profile.displayName = name }
    }

    private func requireAccount() throws { if !signedIn { throw APIError.invalidInput("Sign in with Apple to use social features.") } }

    func myProfile() async throws -> SocialProfile {
        var p = profile
        p.mutedUntil = (mutedUntil ?? .distantPast) > Date() ? mutedUntil : nil
        return p
    }

    func updateSocialProfile(displayName: String?, discoverable: Bool?, shareHours: Bool?) async throws -> StatusResult {
        try requireAccount()
        if let name = displayName?.trimmingCharacters(in: .whitespaces), !name.isEmpty {
            guard (2...30).contains(name.count) else { return StatusResult(ok: false, reason: "name_length") }
            guard moderate(name).action == "ok" else { return StatusResult(ok: false, reason: "name_not_allowed") }
            profile.displayName = name
        }
        if let discoverable { profile.discoverable = discoverable }
        if let shareHours { profile.shareHours = shareHours }
        return StatusResult(ok: true)
    }

    func createMergeTicket() async throws -> String? { nil }
    func redeemMergeTicket(_ ticket: String) async throws -> StatusResult { StatusResult(merged: false) }

    func revokeApple(authorizationCode: String) async throws -> String { "revoked" }

    func deleteAccount() async throws {
        signedIn = false
        profile = SocialProfile(displayName: nil, friendCode: "DINK4ME2", rating: nil, ratedGames: 0, skillBand: nil,
                                discoverable: true, shareHours: true, isAnonymous: true, mutedUntil: nil)
        games = []
    }

    func sendFriendRequest(code: String?, userID: UUID?) async throws -> StatusResult {
        try requireAccount()
        if code?.uppercased() == profile.friendCode { return StatusResult(status: "self") }
        guard (code?.count ?? 0) == 8 || userID != nil else { return StatusResult(status: "not_found") }
        return StatusResult(status: "sent")
    }

    func respondFriendRequest(_ requestID: UUID, accept: Bool) async throws {
        try requireAccount()
        guard let i = incoming.firstIndex(where: { $0.requestId == requestID }) else { return }
        let r = incoming.remove(at: i)
        if accept { friends.append(Friend(userId: r.userId, displayName: r.displayName, rating: 1000, skillBand: .b25_30, weeklyMinutes: 30, gamesThisWeek: 1)) }
    }

    func removeFriend(_ userID: UUID) async throws { friends.removeAll { $0.userId == userID } }

    func block(_ userID: UUID) async throws {
        blocked.insert(userID)
        friends.removeAll { $0.userId == userID }
        for k in posts.keys { posts[k]?.removeAll { $0.userId == userID } }
    }

    func listFriends() async throws -> FriendsList {
        try requireAccount()
        let mine = games.filter { $0.startedAt > Calendar.current.date(byAdding: .day, value: -7, to: Date())! }
            .compactMap(\.durationMinutes).reduce(0, +)
        return FriendsList(friends: friends, incoming: incoming, outgoing: [], myWeeklyMinutes: mine)
    }

    func courtPlayers(facilityID: UUID, nearbyIDs: [UUID]) async throws -> [PlayerCandidate] {
        try requireAccount()
        var list = friends.prefix(1).map { PlayerCandidate(userID: $0.userId, displayName: $0.displayName, isFriend: true, nearby: false, lastSeenMinutes: 8) }
        list.append(PlayerCandidate(userID: UUID(uuidString: "00000000-0000-4000-8000-0000000c0001")!, displayName: "Sam", isFriend: false, nearby: false, lastSeenMinutes: 3))
        list.append(PlayerCandidate(userID: UUID(uuidString: "00000000-0000-4000-8000-0000000c0002")!, displayName: "Alex", isFriend: false, nearby: false, lastSeenMinutes: 12))
        list.append(PlayerCandidate(userID: UUID(uuidString: "00000000-0000-4000-8000-0000000c0003")!, displayName: "Morgan", isFriend: false, nearby: false, lastSeenMinutes: 30))
        return list.filter { !blocked.contains($0.userID) }
    }

    func createGame(facilityID: UUID?, format: GameFormat, slots: [PlayerSlot], isChallenge: Bool, startedAt: Date) async throws -> UUID {
        try requireAccount()
        let id = UUID()
        let players = slots.enumerated().map { i, s in
            GamePlayerDTO(slot: i, team: PlayerSlotPlanner.team(ofSlot: i, format: format), userId: s.userID ?? (s == .me ? me : nil),
                          name: s == .me ? (profile.displayName ?? "You") : s.label, isMe: s == .me)
        }
        games.insert(GameSummary(id: id, facilityId: facilityID, facilityName: nil, format: format, isChallenge: isChallenge,
                                 startedAt: startedAt, endedAt: nil, scoreA: nil, scoreB: nil, winner: nil, status: "in_progress",
                                 myTeam: "a", needsMyConfirmation: false, myRatingChange: nil, players: players), at: 0)
        return id
    }

    func finishGame(_ id: UUID, scoreA: Int, scoreB: Int, endedAt: Date) async throws -> String {
        guard let i = games.firstIndex(where: { $0.id == id }), scoreA != scoreB else { throw APIError.invalidInput("Scores can't be tied.") }
        games[i].scoreA = scoreA; games[i].scoreB = scoreB; games[i].winner = scoreA > scoreB ? "a" : "b"
        games[i].endedAt = max(endedAt, games[i].startedAt.addingTimeInterval(60))
        let hasOtherPlayers = games[i].players.contains { $0.userId != nil && $0.isMe != true }
        games[i].status = hasOtherPlayers ? "pending" : "confirmed"
        if !hasOtherPlayers {
            let change = scoreA > scoreB ? 16.0 : -16.0
            games[i].myRatingChange = change
            profile.rating = (profile.rating ?? 1000) + change
            profile.ratedGames = (profile.ratedGames ?? 0) + 1
        }
        return games[i].status
    }

    func confirmGame(_ id: UUID, agree: Bool) async throws -> String {
        guard let i = games.firstIndex(where: { $0.id == id }) else { return "not_found" }
        games[i].status = agree ? "confirmed" : "disputed"
        games[i].needsMyConfirmation = false
        return games[i].status
    }

    func myGames() async throws -> [GameSummary] {
        try requireAccount()
        return games
    }

    private func moderate(_ text: String) -> (action: String, text: String?) {
        let words = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        func norm(_ w: String) -> String { w.lowercased().replacingOccurrences(of: "1", with: "i").replacingOccurrences(of: "3", with: "e").filter(\.isLetter) }
        if words.contains(where: { blockWords.contains(norm($0)) }) { return ("blocked", nil) }
        var masked = false
        let out = words.map { w -> String in
            guard maskWords.contains(norm(w)) else { return w }
            masked = true
            return String(w.map { $0.isLetter || $0.isNumber ? "*" : $0 })
        }
        return (masked ? "masked" : "ok", out.joined(separator: " "))
    }

    func postMessage(facilityID: UUID, body: String) async throws -> StatusResult {
        try requireAccount()
        if let until = mutedUntil, until > Date() { return StatusResult(status: "muted", mutedUntil: until) }
        guard profile.displayName != nil else { return StatusResult(status: "name_required") }
        let m = moderate(body.trimmingCharacters(in: .whitespacesAndNewlines))
        if m.action == "blocked" {
            mutedUntil = Date().addingTimeInterval(3600)
            return StatusResult(status: "blocked", mutedUntil: mutedUntil)
        }
        let post = CourtPost(id: UUID(), userId: me, displayName: profile.displayName ?? "You", body: m.text ?? body,
                             createdAt: Date(), isMine: true, isFriend: false)
        posts[facilityID, default: seedPosts()].insert(post, at: 0)
        return StatusResult(status: m.action == "masked" ? "masked" : "posted", postId: post.id, text: m.text)
    }

    private func seedPosts() -> [CourtPost] {
        [CourtPost(id: UUID(), userId: friends[0].userId, displayName: "Jordan", body: "Anyone up for doubles around 6? 3.5ish.",
                   createdAt: Date().addingTimeInterval(-1800), isMine: false, isFriend: true),
         CourtPost(id: UUID(), userId: UUID(uuidString: "00000000-0000-4000-8000-0000000c0001")!, displayName: "Sam",
                   body: "Courts 3 and 4 have new nets 🎉", createdAt: Date().addingTimeInterval(-7200), isMine: false, isFriend: false)]
    }

    func listPosts(facilityID: UUID, friendsOnly: Bool) async throws -> [CourtPost] {
        if posts[facilityID] == nil { posts[facilityID] = seedPosts() }
        let list = posts[facilityID]!.filter { !blocked.contains($0.userId ?? UUID()) }
        return friendsOnly ? list.filter { $0.isFriend || $0.isMine } : list
    }

    func reportPost(_ id: UUID, reason: String?) async throws {
        for k in posts.keys { posts[k]?.removeAll { $0.id == id } }
    }

    func deletePost(_ id: UUID) async throws {
        for k in posts.keys { posts[k]?.removeAll { $0.id == id && $0.isMine } }
    }

    // MARK: Friend messages (same rules as the server)

    func sendDirectMessage(to friendID: UUID, body: String) async throws -> StatusResult {
        try requireAccount()
        if let until = mutedUntil, until > Date() { return StatusResult(status: "muted", mutedUntil: until) }
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...500).contains(text.count) else { return StatusResult(status: "invalid_length") }
        guard profile.displayName != nil else { return StatusResult(status: "name_required") }
        guard friends.contains(where: { $0.userId == friendID }), !blocked.contains(friendID) else { return StatusResult(status: "not_friends") }
        let m = moderate(text)
        if m.action == "blocked" {
            mutedUntil = Date().addingTimeInterval(3600)
            return StatusResult(status: "blocked", mutedUntil: mutedUntil)
        }
        let msg = DirectMessage(id: UUID(), body: m.text ?? text, createdAt: Date(), isMine: true, read: false)
        dms[friendID, default: []].append(msg)
        return StatusResult(status: m.action == "masked" ? "masked" : "sent", messageId: msg.id, createdAt: msg.createdAt, text: m.text)
    }

    func listConversations() async throws -> [Conversation] {
        try requireAccount()
        return dms.compactMap { id, list -> Conversation? in
            guard let last = list.last, let f = friends.first(where: { $0.userId == id }), !blocked.contains(id) else { return nil }
            return Conversation(friendId: id, displayName: f.displayName, lastBody: last.body, lastAt: last.createdAt,
                                lastFromMe: last.isMine, unread: list.filter { !$0.isMine && !$0.read }.count)
        }
        .sorted { $0.lastAt > $1.lastAt }
    }

    func listDirectMessages(with friendID: UUID) async throws -> [DirectMessage] {
        try requireAccount()
        guard friends.contains(where: { $0.userId == friendID }), !blocked.contains(friendID) else { return [] }
        dms[friendID] = dms[friendID]?.map { m in var m = m; if !m.isMine { m.read = true }; return m }
        return dms[friendID] ?? []
    }

    func unreadMessageCount() async throws -> Int {
        guard signedIn else { return 0 }
        return dms.filter { !blocked.contains($0.key) }.values.reduce(0) { $0 + $1.filter { !$0.isMine && !$0.read }.count }
    }

    func reportDirectMessage(_ id: UUID) async throws {
        for k in dms.keys { dms[k]?.removeAll { $0.id == id && !$0.isMine } }
    }
}
