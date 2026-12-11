import Foundation
import PickleCore

struct SocialProfile: Decodable, Equatable, Sendable {
    var displayName: String?
    var friendCode: String?
    var rating: Double?
    var ratedGames: Int?
    var skillBand: SkillBand?
    var discoverable: Bool?
    var shareHours: Bool?
    var isAnonymous: Bool?
    var mutedUntil: Date?
}

struct Friend: Decodable, Identifiable, Hashable, Sendable {
    var userId: UUID
    var displayName: String
    var rating: Double?
    var skillBand: SkillBand?
    var weeklyMinutes: Int?
    var gamesThisWeek: Int?
    var id: UUID { userId }

    var candidate: PlayerCandidate { PlayerCandidate(userID: userId, displayName: displayName, isFriend: true, nearby: false) }
}

struct FriendRequest: Decodable, Identifiable, Hashable, Sendable {
    var requestId: UUID
    var userId: UUID
    var displayName: String
    var id: UUID { requestId }
}

struct FriendsList: Decodable, Sendable {
    var friends: [Friend]
    var incoming: [FriendRequest]
    var outgoing: [FriendRequest]
    var myWeeklyMinutes: Int?
    static let empty = FriendsList(friends: [], incoming: [], outgoing: [], myWeeklyMinutes: 0)
}

struct CourtPlayerDTO: Decodable, Sendable {
    var userId: UUID
    var displayName: String
    var isFriend: Bool
    var nearby: Bool
    var lastSeenMinutes: Double?
    var candidate: PlayerCandidate {
        PlayerCandidate(userID: userId, displayName: displayName, isFriend: isFriend, nearby: nearby, lastSeenMinutes: lastSeenMinutes)
    }
}

struct GamePlayerDTO: Decodable, Hashable, Sendable {
    var slot: Int
    var team: String
    var userId: UUID?
    var name: String
    var isMe: Bool?
}

struct GameSummary: Decodable, Identifiable, Hashable, Sendable {
    var id: UUID
    var facilityId: UUID?
    var facilityName: String?
    var format: GameFormat
    var isChallenge: Bool
    var startedAt: Date
    var endedAt: Date?
    var scoreA: Int?
    var scoreB: Int?
    var winner: String?
    var status: String           // in_progress | pending | confirmed | disputed
    var myTeam: String
    var needsMyConfirmation: Bool
    var myRatingChange: Double?
    var players: [GamePlayerDTO]

    var didWin: Bool? { winner.map { $0 == myTeam } }
    var myScore: Int? { myTeam == "a" ? scoreA : scoreB }
    var theirScore: Int? { myTeam == "a" ? scoreB : scoreA }
    var durationMinutes: Int? { endedAt.map { max(1, Int($0.timeIntervalSince(startedAt) / 60)) } }
    var partners: [GamePlayerDTO] { players.filter { $0.team == myTeam && $0.isMe != true } }
    var opponents: [GamePlayerDTO] { players.filter { $0.team != myTeam } }
}

struct CourtPost: Decodable, Identifiable, Hashable, Sendable {
    var id: UUID
    var userId: UUID?
    var displayName: String
    var body: String
    var createdAt: Date
    var isMine: Bool
    var isFriend: Bool
}

/// One chat with a friend, newest first in the Friends tab.
struct Conversation: Decodable, Identifiable, Hashable, Sendable {
    var friendId: UUID
    var displayName: String
    var lastBody: String
    var lastAt: Date
    var lastFromMe: Bool
    var unread: Int
    var id: UUID { friendId }
}

struct DirectMessage: Decodable, Identifiable, Hashable, Sendable {
    var id: UUID
    var body: String
    var createdAt: Date
    var isMine: Bool
    /// For my messages: the friend has opened the chat since.
    var read: Bool
}

struct StatusResult: Decodable, Sendable {
    var status: String?
    var ok: Bool?
    var reason: String?
    var gameId: UUID?
    var postId: UUID?
    var messageId: UUID?
    var createdAt: Date?
    var text: String?
    var mutedUntil: Date?
    var hidden: Bool?
    var merged: Bool?
    var deleted: Bool?
}
