import Foundation
import Observation
import PickleCore

/// Starting, finishing and confirming games; history and weekly time. Game start/end also send check-ins,
/// which sharpen session lengths and live counts at the court.
@Observable
@MainActor
final class GameService {
    struct ActiveGame: Codable, Equatable {
        var id: UUID
        var facilityID: UUID?
        var facilityName: String?
        var outdoor: Bool
        var format: GameFormat
        var startedAt: Date
        var slotNames: [String]
        var isChallenge: Bool
    }

    private(set) var active: ActiveGame?
    private(set) var history: [GameSummary] = []
    private(set) var friendsList: FriendsList = .empty
    private(set) var conversations: [Conversation] = []
    var unreadMessages: Int { conversations.reduce(0) { $0 + $1.unread } }
    private(set) var isLoading = false

    @ObservationIgnored private let social: SocialRepository
    @ObservationIgnored private let presence: PresenceService
    @ObservationIgnored private let health: HealthService
    @ObservationIgnored private let prefs: PreferencesStore
    @ObservationIgnored private let store: LocalStore
    @ObservationIgnored private let analytics: ProfileRepository
    private static let key = "active_game"

    init(social: SocialRepository, presence: PresenceService, health: HealthService, prefs: PreferencesStore,
         store: LocalStore, analytics: ProfileRepository) {
        self.social = social
        self.presence = presence
        self.health = health
        self.prefs = prefs
        self.store = store
        self.analytics = analytics
        self.active = store.load(ActiveGame.self, key: Self.key)
    }

    var weeklyMinutes: Int { friendsList.myWeeklyMinutes ?? 0 }
    var gamesThisWeek: Int {
        let start = Calendar(identifier: .iso8601).dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return history.filter { $0.startedAt >= start }.count
    }
    var pendingConfirmations: [GameSummary] { history.filter(\.needsMyConfirmation) }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        async let h = try? social.myGames()
        async let f = try? social.listFriends()
        async let c = try? social.listConversations()
        history = await h ?? history
        friendsList = await f ?? friendsList
        conversations = await c ?? conversations
    }

    func candidates(at facility: Facility?, nearbyIDs: [UUID]) async -> [PlayerCandidate] {
        var list: [PlayerCandidate] = []
        if let facility { list = (try? await social.courtPlayers(facilityID: facility.id, nearbyIDs: nearbyIDs)) ?? [] }
        // Friends not at the court are still selectable (ranked last).
        for f in friendsList.friends where !list.contains(where: { $0.userID == f.userId }) {
            list.append(PlayerCandidate(userID: f.userId, displayName: f.displayName, isFriend: true, nearby: nearbyIDs.contains(f.userId),
                                        lastSeenMinutes: nil))
        }
        return PlayerSlotPlanner.rank(list)
    }

    func start(at facility: Facility?, format: GameFormat, slots: [PlayerSlot], isChallenge: Bool, withFriend: Bool = false) async throws {
        let now = Date()
        let id = try await social.createGame(facilityID: facility?.id, format: format, slots: slots, isChallenge: isChallenge, startedAt: now)
        let game = ActiveGame(id: id, facilityID: facility?.id, facilityName: facility?.name, outdoor: facility?.indoorOutdoor != .indoor,
                              format: format, startedAt: now, slotNames: slots.map(\.label), isChallenge: isChallenge)
        active = game
        store.save(game, key: Self.key)
        if let facility { presence.game(.gameStart, at: facility) }
        await analytics.logEvent(isChallenge ? "challenge_sent" : "game_started", facilityID: facility?.id, props: [
            "format": .string(format.rawValue),
            "registered_players": .int(slots.filter { $0.userID != nil }.count),
            "friend_role": .string(isChallenge ? "opponent" : (withFriend ? "partner" : "none")),
        ])
    }

    /// Scores are from the logging player's team (A) point of view.
    func finish(myScore: Int, theirScore: Int, facility: Facility?) async throws -> String {
        guard let game = active else { return "none" }
        let end = Date()
        let status = try await social.finishGame(game.id, scoreA: myScore, scoreB: theirScore, endedAt: end)
        active = nil
        store.remove(key: Self.key)
        if let facility { presence.game(.gameEnd, at: facility) }
        if prefs.healthEnabled { await health.saveWorkout(start: game.startedAt, end: end, outdoor: game.outdoor) }
        await analytics.logEvent("game_logged", facilityID: game.facilityID, props: [
            "format": .string(game.format.rawValue), "minutes": .int(Int(end.timeIntervalSince(game.startedAt) / 60)),
            "won": .bool(myScore > theirScore), "status": .string(status),
        ])
        await refresh()
        return status
    }

    func cancelActive() {
        active = nil
        store.remove(key: Self.key)
    }

    func confirm(_ game: GameSummary, agree: Bool) async {
        _ = try? await social.confirmGame(game.id, agree: agree)
        await analytics.logEvent("game_confirmed", facilityID: game.facilityId, props: ["agree": .bool(agree)])
        await refresh()
    }

    func healthStats(for game: GameSummary) async -> GameHealthStats? {
        guard prefs.healthEnabled, let end = game.endedAt else { return nil }
        return await health.stats(start: game.startedAt, end: end)
    }
}
