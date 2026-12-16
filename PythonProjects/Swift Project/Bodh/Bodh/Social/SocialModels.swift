import Foundation
import BodhKit

struct Profile: Codable, Equatable {
    let id: UUID
    var displayName: String
    let friendCode: String
    /// Friends may see today's verse and the reveal emblem (off by default, enforced by the server).
    var shareDailyVerse: Bool
    /// Friends may see that you revealed today, without the verse.
    var shareActivity: Bool
    /// Others may send you requests using your friend code.
    var acceptRequests: Bool

    enum CodingKeys: String, CodingKey {
        case id, displayName = "display_name", friendCode = "friend_code", shareDailyVerse = "share_daily_verse",
             shareActivity = "share_activity", acceptRequests = "accept_requests"
    }
}

struct FriendRequest: Codable, Identifiable, Equatable {
    let id: UUID
    let otherID: UUID
    let otherName: String
    let incoming: Bool
    let createdAt: Date
    enum CodingKeys: String, CodingKey {
        case id, otherID = "other_id", otherName = "other_name", incoming, createdAt = "created_at"
    }
}

/// One friend's most recent day, filtered by the server according to that friend's privacy settings.
struct FeedItem: Codable, Identifiable, Equatable {
    let friendID: UUID
    let displayName: String
    let dayKey: String?
    /// Present only if the friend shares their daily verse.
    let quoteID: String?
    /// Present only if the friend shares their daily verse.
    let reveal: RevealKind?
    let revealedAt: Date?
    var reactions: [String: Int]
    var myReaction: String?
    var id: UUID { friendID }

    enum CodingKeys: String, CodingKey {
        case friendID = "friend_id", displayName = "display_name", dayKey = "day_key", quoteID = "quote_id",
             reveal, revealedAt = "revealed_at", reactions, myReaction = "my_reaction"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        friendID = try c.decode(UUID.self, forKey: .friendID)
        displayName = try c.decode(String.self, forKey: .displayName)
        dayKey = try c.decodeIfPresent(String.self, forKey: .dayKey)
        quoteID = try c.decodeIfPresent(String.self, forKey: .quoteID)
        // An unknown reveal (newer app version) degrades to "no emblem" instead of failing the feed.
        reveal = (try? c.decodeIfPresent(String.self, forKey: .reveal)).flatMap { $0.flatMap(RevealKind.init(rawValue:)) }
        revealedAt = try c.decodeIfPresent(Date.self, forKey: .revealedAt)
        reactions = try c.decodeIfPresent([String: Int].self, forKey: .reactions) ?? [:]
        myReaction = try c.decodeIfPresent(String.self, forKey: .myReaction)
    }

    init(friendID: UUID, displayName: String, dayKey: String?, quoteID: String?, reveal: RevealKind?,
         revealedAt: Date?, reactions: [String: Int] = [:], myReaction: String? = nil) {
        self.friendID = friendID; self.displayName = displayName; self.dayKey = dayKey; self.quoteID = quoteID
        self.reveal = reveal; self.revealedAt = revealedAt; self.reactions = reactions; self.myReaction = myReaction
    }
}

struct SyncSnapshot: Codable {
    let seed: String?
    let days: [RemoteDay]
    let favorites: [RemoteFavorite]
}

struct RemoteDay: Codable {
    let dayKey: String
    let quoteID: String
    let reveal: String
    let timeZone: String
    let contentVersion: String
    let assignedAt: Date
    let revealedAt: Date?
    enum CodingKeys: String, CodingKey {
        case dayKey = "day_key", quoteID = "quote_id", reveal, timeZone = "time_zone",
             contentVersion = "content_version", assignedAt = "assigned_at", revealedAt = "revealed_at"
    }
    var assignment: DailyAssignment? {
        RevealKind(rawValue: reveal).map {
            DailyAssignment(dayKey: dayKey, quoteID: quoteID, reveal: $0, timeZoneID: timeZone,
                            contentVersion: contentVersion, assignedAt: assignedAt, revealedAt: revealedAt)
        }
    }
}

struct RemoteFavorite: Codable {
    let quoteID: String
    let createdAt: Date
    enum CodingKeys: String, CodingKey { case quoteID = "quote_id", createdAt = "created_at" }
}

enum ReportReason: String, CaseIterable, Identifiable {
    case spam, harassment, impersonation, inappropriateName = "inappropriate_name", other
    var id: String { rawValue }
    var label: String {
        switch self {
        case .spam: "Spam"
        case .harassment: "Harassment"
        case .impersonation: "Impersonation"
        case .inappropriateName: "Inappropriate name"
        case .other: "Something else"
        }
    }
}

/// The fixed set of reactions; the server rejects anything else.
let allowedReactions = ["🙏", "🪷", "✨", "❤️", "🔥"]

enum SocialError: LocalizedError, Equatable {
    case notConfigured, notSignedIn, server(String), network, rateLimited, invalidCode, appleSignInFailed

    var errorDescription: String? {
        switch self {
        case .notConfigured: "Friends aren't set up in this build."
        case .notSignedIn: "Please sign in first."
        case .server(let m): m
        case .network: "Couldn't reach Bodh. Check your connection and try again."
        case .rateLimited: "Too many attempts. Please wait a little and try again."
        case .invalidCode: "That friend code wasn't found."
        case .appleSignInFailed: "Sign in with Apple didn't complete."
        }
    }
}

/// Everything the social layer needs from a server. Implemented by Supabase and, for tests, in memory.
protocol SocialBackend: AnyObject {
    var isSignedIn: Bool { get }
    func signInWithApple(idToken: String, nonce: String) async throws
    func signOut()
    func ensureProfile(suggestedName: String?) async throws -> Profile
    func updateProfile(_ p: Profile) async throws -> Profile
    func friends() async throws -> [FeedItem]
    func requests() async throws -> [FriendRequest]
    func sendRequest(code: String) async throws
    func respond(to request: UUID, accept: Bool) async throws
    func removeFriend(_ id: UUID) async throws
    func block(_ id: UUID) async throws
    func report(_ id: UUID, reason: ReportReason, details: String?) async throws
    func createInvite() async throws -> String
    func acceptInvite(token: String) async throws -> String
    func publish(_ a: DailyAssignment) async throws
    func react(friend: UUID, dayKey: String, emoji: String?) async throws
    func setFavorite(_ quoteID: String, on: Bool) async throws
    func pullSync() async throws -> SyncSnapshot
    func pushSeed(_ seed: String) async throws
    func deleteAccount() async throws
}
