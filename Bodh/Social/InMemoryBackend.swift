#if DEBUG
import Foundation
import BodhKit

/// A fake server for UI tests and previews (`-UITestMode`). Never compiled into Release builds and
/// never presented as the real service.
final class InMemoryBackend: SocialBackend {
    private(set) var isSignedIn = false
    private var profile: Profile?
    private var feed: [FeedItem]
    private var pending: [FriendRequest]
    private var favorites: [String: Date] = [:]
    private var days: [String: DailyAssignment] = [:]

    init(library: QuoteLibrary) {
        let gita = library.quotes.first { $0.scripture == .bhagavadGita }?.id
        let ram = library.quotes.first { $0.scripture == .valmikiRamayana }?.id
        let today = LocalDay(date: Date()).key
        feed = [
            FeedItem(friendID: UUID(), displayName: "Asha", dayKey: today, quoteID: gita, reveal: .bloomingLotus,
                     revealedAt: Date(), reactions: ["🙏": 2]),
            FeedItem(friendID: UUID(), displayName: "Vikram", dayKey: today, quoteID: ram, reveal: .floatingDiya,
                     revealedAt: Date(), reactions: [:]),
            FeedItem(friendID: UUID(), displayName: "Meera", dayKey: today, quoteID: nil, reveal: nil, revealedAt: Date()),
        ]
        pending = [FriendRequest(id: UUID(), otherID: UUID(), otherName: "Rohan", incoming: true, createdAt: Date())]
    }

    func signInWithApple(idToken: String, nonce: String) async throws { isSignedIn = true }
    func signIn() { isSignedIn = true }
    func signOut() { isSignedIn = false; profile = nil }

    func ensureProfile(suggestedName: String?) async throws -> Profile {
        guard isSignedIn else { throw SocialError.notSignedIn }
        if let profile { return profile }
        let p = Profile(id: UUID(), displayName: suggestedName ?? "Tester", friendCode: "BODH-7Q4KMP",
                        shareDailyVerse: false, shareActivity: true, acceptRequests: true)
        profile = p
        return p
    }

    func updateProfile(_ p: Profile) async throws -> Profile { profile = p; return p }
    func friends() async throws -> [FeedItem] { feed }
    func requests() async throws -> [FriendRequest] { pending }

    func sendRequest(code: String) async throws {
        guard code.uppercased().hasPrefix("BODH-"), code.count == 11 else { throw SocialError.invalidCode }
        pending.append(FriendRequest(id: UUID(), otherID: UUID(), otherName: "Friend \(code.suffix(4))", incoming: false, createdAt: Date()))
    }

    func respond(to request: UUID, accept: Bool) async throws {
        guard let r = pending.first(where: { $0.id == request }) else { return }
        pending.removeAll { $0.id == request }
        if accept { feed.append(FeedItem(friendID: r.otherID, displayName: r.otherName, dayKey: nil, quoteID: nil, reveal: nil, revealedAt: nil)) }
    }

    func removeFriend(_ id: UUID) async throws { feed.removeAll { $0.friendID == id } }
    func block(_ id: UUID) async throws { feed.removeAll { $0.friendID == id } }
    func report(_ id: UUID, reason: ReportReason, details: String?) async throws {}
    func createInvite() async throws -> String { "test-invite-token" }
    func acceptInvite(token: String) async throws -> String { "Asha" }
    func publish(_ a: DailyAssignment) async throws { days[a.dayKey] = a }

    func react(friend: UUID, dayKey: String, emoji: String?) async throws {
        guard let i = feed.firstIndex(where: { $0.friendID == friend }) else { return }
        if let old = feed[i].myReaction { feed[i].reactions[old, default: 1] -= 1 }
        feed[i].myReaction = emoji
        if let emoji { feed[i].reactions[emoji, default: 0] += 1 }
        feed[i].reactions = feed[i].reactions.filter { $0.value > 0 }
    }

    func setFavorite(_ quoteID: String, on: Bool) async throws { favorites[quoteID] = on ? Date() : nil }
    func pullSync() async throws -> SyncSnapshot { SyncSnapshot(seed: nil, days: [], favorites: []) }
    func pushSeed(_ seed: String) async throws {}
    func deleteAccount() async throws { signOut() }
}
#endif
