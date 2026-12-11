import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import PickleCore

/// Sign in with Apple. The anonymous session's contributions are merged into the new account via a one-time
/// server ticket, so nothing a player reported before signing in is lost.
@Observable
@MainActor
final class AccountService {
    private(set) var hasAccount = false
    private(set) var profile: SocialProfile?
    var errorMessage: String?

    @ObservationIgnored private let social: SocialRepository
    @ObservationIgnored private let client: SupabaseClient?
    @ObservationIgnored private let demo: DemoSocial?
    @ObservationIgnored private let analytics: ProfileRepository
    @ObservationIgnored private var rawNonce: String?

    init(social: SocialRepository, client: SupabaseClient?, demo: DemoSocial?, analytics: ProfileRepository) {
        self.social = social
        self.client = client
        self.demo = demo
        self.analytics = analytics
    }

    var needsName: Bool { hasAccount && (profile?.displayName ?? "").isEmpty }
    var myUserID: UUID? { get async { await client?.currentUserID ?? (demo == nil ? nil : UUID(uuidString: "00000000-0000-4000-8000-00000000d1a5")) } }
    var isDemo: Bool { demo != nil }

    func refresh() async {
        if let demo { hasAccount = await demo.signedIn } else { hasAccount = await client?.hasAccount ?? false }
        profile = hasAccount ? (try? await social.myProfile()) : nil
    }

    // MARK: Sign in with Apple

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        rawNonce = nonce
        request.requestedScopes = [.fullName]
        request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func complete(_ result: Result<ASAuthorization, Error>) async {
        errorMessage = nil
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled { errorMessage = "Sign in with Apple didn't complete. Please try again." }
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken, let token = String(data: tokenData, encoding: .utf8),
                  let nonce = rawNonce, let client else {
                errorMessage = "Sign in with Apple didn't return a valid token."
                return
            }
            do {
                let ticket = try? await social.createMergeTicket()       // only exists for anonymous sessions
                _ = try await client.signInWithApple(idToken: token, rawNonce: nonce)
                if let ticket { _ = try? await social.redeemMergeTicket(ticket) }
                await refresh()
                if needsName, let given = credential.fullName?.givenName, !given.isEmpty {
                    _ = try? await social.updateSocialProfile(displayName: given, discoverable: nil, shareHours: nil)
                    await refresh()
                }
                await analytics.logEvent("sign_in", facilityID: nil, props: ["method": .string("apple")])
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Couldn't sign in. Please try again."
            }
        }
    }

    func demoSignIn() async {
        await demo?.signIn(name: nil)
        await refresh()
    }

    /// nil on success, otherwise a message to show.
    func setDisplayName(_ name: String) async -> String? {
        do {
            let r = try await social.updateSocialProfile(displayName: name, discoverable: nil, shareHours: nil)
            if r.ok == true { await refresh(); return nil }
            return r.reason == "name_length" ? "Use 2–30 characters." : "Please choose a different name."
        } catch {
            return (error as? LocalizedError)?.errorDescription
        }
    }

    func setSharing(discoverable: Bool? = nil, shareHours: Bool? = nil) async {
        _ = try? await social.updateSocialProfile(displayName: nil, discoverable: discoverable, shareHours: shareHours)
        await refresh()
    }

    /// Deletion re-confirms with Apple to get a fresh authorization code, revokes the app's Apple token on the
    /// server, then deletes the account. Cancelling the Apple sheet cancels the deletion.
    func deleteAccount() async -> String? {
        var revoked = "demo"
        if !isDemo {
            let code: String
            do {
                code = try await AppleReauthorizer().authorizationCode()
            } catch AppleReauthorizer.Failure.canceled {
                return "Deletion cancelled. Confirm with Apple to delete your account."
            } catch {
                return "Couldn't confirm with Apple. Please try again."
            }
            // Revocation failing (e.g. Apple unreachable) must not trap the user in an account they want gone.
            revoked = (try? await social.revokeApple(authorizationCode: code)) ?? "error"
        }
        do {
            try await social.deleteAccount()
            await analytics.logEvent("account_deleted", facilityID: nil, props: ["apple_revoke": .string(revoked)])
            await refresh()
            return nil
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? "Couldn't delete your account. Please try again."
        }
    }

    func signOut() async {
        await client?.signOut()
        await refresh()
    }

    private static func randomNonce(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in chars[Int(generator.next() % UInt64(chars.count))] })
    }
}
