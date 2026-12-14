import Foundation
import BodhKit

/// Talks to Supabase over plain HTTPS (no SDK). Uses only the public anon key plus the signed-in
/// user's own access token; every write goes through security-definer RPCs that check auth.uid().
final class SupabaseBackend: SocialBackend {
    struct Session: Codable {
        var accessToken: String
        var refreshToken: String
        var expiresAt: Date
        var userID: UUID
    }

    private let baseURL: URL
    private let anonKey: String
    private let http: URLSession
    private var session: Session? {
        didSet { Keychain.set(session.flatMap { try? JSONEncoder().encode($0) }, for: "supabase") }
    }

    init(baseURL: URL, anonKey: String, http: URLSession = .shared) {
        self.baseURL = baseURL
        self.anonKey = anonKey
        self.http = http
        session = Keychain.get("supabase").flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    var isSignedIn: Bool { session != nil }

    // MARK: Auth

    private struct TokenResponse: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        struct User: Decodable { let id: UUID }
        let user: User
    }

    func signInWithApple(idToken: String, nonce: String) async throws {
        let r: TokenResponse = try await authCall("id_token", body: ["provider": "apple", "id_token": idToken, "nonce": nonce])
        session = Session(accessToken: r.access_token, refreshToken: r.refresh_token,
                          expiresAt: Date().addingTimeInterval(r.expires_in), userID: r.user.id)
    }

    func signOut() {
        if let token = session?.accessToken {
            var req = URLRequest(url: baseURL.appending(path: "auth/v1/logout"))
            req.httpMethod = "POST"
            req.setValue(anonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            Task { _ = try? await http.data(for: req) }
        }
        session = nil
    }

    private func authCall<T: Decodable>(_ grant: String, body: [String: String]) async throws -> T {
        var comps = URLComponents(url: baseURL.appending(path: "auth/v1/token"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "grant_type", value: grant)]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await send(req)
        guard (200..<300).contains(resp.statusCode) else {
            if grant == "refresh_token" { session = nil }
            throw Self.error(from: data, status: resp.statusCode)
        }
        return try Self.decoder.decode(T.self, from: data)
    }

    private func validToken() async throws -> String {
        guard let s = session else { throw SocialError.notSignedIn }
        if s.expiresAt.timeIntervalSinceNow > 60 { return s.accessToken }
        let r: TokenResponse = try await authCall("refresh_token", body: ["refresh_token": s.refreshToken])
        session = Session(accessToken: r.access_token, refreshToken: r.refresh_token,
                          expiresAt: Date().addingTimeInterval(r.expires_in), userID: r.user.id)
        return r.access_token
    }

    // MARK: RPC

    private func rpc<T: Decodable>(_ name: String, _ params: [String: Any?] = [:]) async throws -> T {
        let data = try await rpcData(name, params)
        return try Self.decoder.decode(T.self, from: data)
    }

    private func rpcVoid(_ name: String, _ params: [String: Any?] = [:]) async throws {
        _ = try await rpcData(name, params)
    }

    private func rpcData(_ name: String, _ params: [String: Any?]) async throws -> Data {
        let token = try await validToken()
        var req = URLRequest(url: baseURL.appending(path: "rest/v1/rpc/\(name)"))
        req.httpMethod = "POST"
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: params.mapValues { $0 ?? NSNull() })
        let (data, resp) = try await send(req)
        if resp.statusCode == 401 { session = nil; throw SocialError.notSignedIn }
        guard (200..<300).contains(resp.statusCode) else { throw Self.error(from: data, status: resp.statusCode) }
        return data
    }

    private func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, resp) = try await http.data(for: req)
            guard let h = resp as? HTTPURLResponse else { throw SocialError.network }
            return (data, h)
        } catch let e as SocialError { throw e } catch { throw SocialError.network }
    }

    static func error(from data: Data, status: Int) -> SocialError {
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let message = (obj?["message"] ?? obj?["msg"] ?? obj?["error_description"]) as? String ?? ""
        if message.contains("rate_limited") || status == 429 { return .rateLimited }
        if message.contains("invalid_code") { return .invalidCode }
        // Server messages raised by our own functions are written for people; anything else is generic.
        if let range = message.range(of: "bodh: ") { return .server(String(message[range.upperBound...])) }
        return .server("Something went wrong (\(status)). Please try again.")
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let s = try dec.singleValueContainer().decode(String.self)
            if let date = parseTimestamp(s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "Bad date \(s)"))
        }
        return d
    }()

    /// Postgres returns timestamps like 2026-12-12T08:01:02.123456+00:00.
    static func parseTimestamp(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    static func timestamp(_ d: Date?) -> String? {
        d.map { ISO8601DateFormatter().string(from: $0) }
    }

    // MARK: SocialBackend

    func ensureProfile(suggestedName: String?) async throws -> Profile {
        try await rpc("ensure_profile", ["p_display_name": suggestedName])
    }

    func updateProfile(_ p: Profile) async throws -> Profile {
        try await rpc("update_profile", ["p_display_name": p.displayName, "p_share_daily_verse": p.shareDailyVerse,
                                         "p_share_activity": p.shareActivity, "p_accept_requests": p.acceptRequests])
    }

    func friends() async throws -> [FeedItem] { try await rpc("friend_feed") }
    func requests() async throws -> [FriendRequest] { try await rpc("list_friend_requests") }
    func sendRequest(code: String) async throws {
        let status: String = try await rpc("send_friend_request", ["p_code": code])
        if status == "invalid_code" { throw SocialError.invalidCode }
    }
    func respond(to request: UUID, accept: Bool) async throws {
        try await rpcVoid("respond_friend_request", ["p_request": request.uuidString, "p_accept": accept])
    }
    func removeFriend(_ id: UUID) async throws { try await rpcVoid("remove_friend", ["p_friend": id.uuidString]) }
    func block(_ id: UUID) async throws { try await rpcVoid("block_user", ["p_user": id.uuidString]) }
    func report(_ id: UUID, reason: ReportReason, details: String?) async throws {
        try await rpcVoid("report_user", ["p_user": id.uuidString, "p_reason": reason.rawValue, "p_details": details])
    }
    func createInvite() async throws -> String { try await rpc("create_invite") }
    func acceptInvite(token: String) async throws -> String { try await rpc("accept_invite", ["p_token": token]) }

    func publish(_ a: DailyAssignment) async throws {
        try await rpcVoid("record_day", ["p_day_key": a.dayKey, "p_quote_id": a.quoteID, "p_reveal": a.reveal.rawValue,
                                         "p_time_zone": a.timeZoneID, "p_content_version": a.contentVersion,
                                         "p_assigned_at": Self.timestamp(a.assignedAt), "p_revealed_at": Self.timestamp(a.revealedAt)])
    }

    func react(friend: UUID, dayKey: String, emoji: String?) async throws {
        try await rpcVoid("set_reaction", ["p_friend": friend.uuidString, "p_day_key": dayKey, "p_emoji": emoji])
    }

    func setFavorite(_ quoteID: String, on: Bool) async throws {
        try await rpcVoid("set_favorite", ["p_quote_id": quoteID, "p_on": on])
    }

    func pullSync() async throws -> SyncSnapshot { try await rpc("my_sync") }
    func pushSeed(_ seed: String) async throws { try await rpcVoid("set_seed", ["p_seed": seed]) }

    func deleteAccount() async throws {
        try await rpcVoid("delete_my_account")
        session = nil
    }
}
