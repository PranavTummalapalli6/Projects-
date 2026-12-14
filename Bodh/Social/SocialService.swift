import SwiftUI
import BodhKit
import AuthenticationServices
import CryptoKit

/// The app's view of friends, sync and account. Works without a backend (guest mode) and
/// never blocks the daily quote on the network.
@MainActor
final class SocialService: ObservableObject {
    @Published private(set) var profile: Profile?
    @Published private(set) var feed: [FeedItem] = []
    @Published private(set) var requests: [FriendRequest] = []
    @Published private(set) var isLoading = false
    @Published var lastError: String?

    private let backend: SocialBackend?
    private var ledger: LedgerStore?
    private var library: QuoteLibrary?
    private var settings: SharedSettings?
    private var currentNonce: String?

    init(config: AppConfig) {
        #if DEBUG
        if config.isUITesting {
            let b = InMemoryBackend(library: .bundled)
            if ProcessInfo.processInfo.arguments.contains("-UITestSignedIn") { b.signIn() }
            backend = b
            return
        }
        #endif
        if let url = config.supabaseURL, let key = config.supabaseAnonKey {
            backend = SupabaseBackend(baseURL: url, anonKey: key)
        } else {
            backend = nil
        }
    }

    /// Whether this build can talk to a server at all.
    var isAvailable: Bool { backend != nil }
    var isSignedIn: Bool { backend?.isSignedIn == true }

    func attach(ledger: LedgerStore, library: QuoteLibrary, settings: SharedSettings) {
        self.ledger = ledger
        self.library = library
        self.settings = settings
    }

    // MARK: Sign in with Apple

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        currentNonce = nonce
        request.requestedScopes = [.fullName]
        request.nonce = Self.sha256(nonce)
    }

    func completeAppleSignIn(_ result: Result<ASAuthorization, Error>) async throws {
        guard let backend else { throw SocialError.notConfigured }
        switch result {
        case .failure(let e):
            if (e as? ASAuthorizationError)?.code == .canceled { throw CancellationError() }
            throw SocialError.appleSignInFailed
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = cred.identityToken, let token = String(data: tokenData, encoding: .utf8),
                  let nonce = currentNonce else { throw SocialError.appleSignInFailed }
            try await backend.signInWithApple(idToken: token, nonce: nonce)
            let name = cred.fullName?.givenName
            profile = try await backend.ensureProfile(suggestedName: name)
            await syncAfterSignIn()
            await refresh()
        }
    }

    #if DEBUG
    /// UI-test-only shortcut that signs in to the in-memory backend.
    func signInForTesting() async {
        guard let b = backend as? InMemoryBackend else { return }
        b.signIn()
        profile = try? await b.ensureProfile(suggestedName: "Tester")
        await refresh()
    }
    #endif

    func signOut() {
        backend?.signOut()
        profile = nil
        feed = []
        requests = []
    }

    func deleteAccount() async throws {
        guard let backend else { throw SocialError.notConfigured }
        try await backend.deleteAccount()
        signOut()
    }

    // MARK: Data

    func refreshIfSignedIn() async {
        guard isSignedIn else { return }
        if profile == nil { profile = try? await backend?.ensureProfile(suggestedName: nil) }
        await refresh()
    }

    func refresh() async {
        guard let backend, backend.isSignedIn else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let f = backend.friends()
            async let r = backend.requests()
            feed = try await f.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            requests = try await r
        } catch {
            report(error)
        }
    }

    /// Uploads the day for sync. The server decides what friends may see, from the privacy settings.
    func publishTodayIfAllowed(_ a: DailyAssignment) async {
        guard let backend, backend.isSignedIn else { return }
        do { try await backend.publish(a) } catch { /* retried on the next sync */ }
    }

    func syncFavorite(_ quoteID: String, on: Bool) async {
        guard let backend, backend.isSignedIn else { return }
        try? await backend.setFavorite(quoteID, on: on)
    }

    /// First sign-in on a device: adopt the account's seed if it has one (so a reinstall keeps the
    /// same sequence), otherwise upload this device's seed; then merge history and favourites both ways.
    private func syncAfterSignIn() async {
        guard let backend, let ledger else { return }
        do {
            let snap = try await backend.pullSync()
            let remoteDays = snap.days.compactMap(\.assignment)
            let favs = Dictionary(snap.favorites.map { ($0.quoteID, $0.createdAt) }, uniquingKeysWith: { a, _ in a })
            ledger.merge(remote: remoteDays, favorites: favs, remoteSeed: snap.seed)
            let local = ledger.load()
            if snap.seed == nil { try await backend.pushSeed(local.userSeed) }
            let remoteKeys = Set(remoteDays.map(\.dayKey))
            for a in local.orderedAssignments where !remoteKeys.contains(a.dayKey) { try? await backend.publish(a) }
            for (q, _) in local.favorites where favs[q] == nil { try? await backend.setFavorite(q, on: true) }
            AppModel.shared.refreshToday()
        } catch {
            report(error)
        }
    }

    func updatePrivacy(_ change: (inout Profile) -> Void) async {
        guard let backend, var p = profile else { return }
        change(&p)
        let old = profile
        profile = p
        do { profile = try await backend.updateProfile(p) } catch { profile = old; report(error) }
    }

    func sendRequest(code: String) async -> Bool {
        guard let backend else { return false }
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        do { try await backend.sendRequest(code: cleaned); await refresh(); return true } catch { report(error); return false }
    }

    func respond(_ r: FriendRequest, accept: Bool) async {
        do { try await backend?.respond(to: r.id, accept: accept); await refresh() } catch { report(error) }
    }

    func remove(_ f: FeedItem) async {
        do { try await backend?.removeFriend(f.friendID); await refresh() } catch { report(error) }
    }

    func block(_ id: UUID) async {
        do { try await backend?.block(id); await refresh() } catch { report(error) }
    }

    func report(_ id: UUID, reason: ReportReason, details: String?) async -> Bool {
        do { try await backend?.report(id, reason: reason, details: details); return true } catch { report(error); return false }
    }

    func inviteURL(host: String?) async -> URL? {
        guard let backend else { return nil }
        do {
            let token = try await backend.createInvite()
            if let host, !host.isEmpty { return URL(string: "https://\(host)/i/\(token)") }
            return URL(string: "bodh://invite/\(token)")
        } catch { report(error); return nil }
    }

    func acceptInvite(token: String) async -> String? {
        do { let name = try await backend?.acceptInvite(token: token); await refresh(); return name } catch { report(error); return nil }
    }

    func react(_ item: FeedItem, emoji: String) async {
        guard let backend, let day = item.dayKey, let i = feed.firstIndex(of: item) else { return }
        let new = item.myReaction == emoji ? nil : emoji
        var updated = item
        if let old = updated.myReaction { updated.reactions[old, default: 1] -= 1 }
        if let new { updated.reactions[new, default: 0] += 1 }
        updated.reactions = updated.reactions.filter { $0.value > 0 }
        updated.myReaction = new
        feed[i] = updated
        do { try await backend.react(friend: item.friendID, dayKey: day, emoji: new) } catch { feed[i] = item; report(error) }
    }

    private func report(_ error: Error) {
        if error is CancellationError { return }
        lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        if (error as? SocialError) == .notSignedIn { profile = nil }
    }

    // MARK: Nonce helpers

    nonisolated static func randomNonce(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        return String(bytes.map { chars[Int($0) % chars.count] })
    }

    nonisolated static func sha256(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
