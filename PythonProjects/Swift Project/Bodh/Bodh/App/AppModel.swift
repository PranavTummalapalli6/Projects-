import SwiftUI
import BodhKit
import WidgetKit

enum AppTab: Hashable { case today, friends, collection, settings }

/// App-wide state. Owns the local-first data (ledger, settings) and the services.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let config = AppConfig.current
    let library = QuoteLibrary.bundled
    let settings: SharedSettings
    let ledger: LedgerStore
    let haptics: HapticService
    let audio: AudioService
    let motion = MotionService()
    let notifications: NotificationService
    let social: SocialService

    @Published var selectedTab: AppTab = .today
    @Published private(set) var today: DailyAssignment
    @Published private(set) var favorites: [String: Date] = [:]
    @Published private(set) var history: [DailyAssignment] = []
    @Published var onboardingComplete: Bool
    @Published var pendingInviteToken: String?
    /// Bumped whenever a preference that views read changes.
    @Published var settingsRevision = 0

    private init() {
        let config = AppConfig.current
        settings = SharedSettings(appGroup: config.appGroup)
        let url = LedgerStore.defaultURL(appGroup: config.appGroup)
        if config.resetState {
            try? FileManager.default.removeItem(at: url)
            settings.defaults.removePersistentDomain(forName: config.appGroup ?? Bundle.main.bundleIdentifier ?? "")
        }
        ledger = LedgerStore(url: url)
        haptics = HapticService(settings: settings)
        audio = AudioService(settings: settings)
        notifications = NotificationService(settings: settings, ledger: ledger, library: QuoteLibrary.bundled)
        social = SocialService(config: config)
        onboardingComplete = settings.onboardingComplete
        Self.applyRevealCorrection(ledger: ledger, preference: settings.scripturePreference)
        today = Self.debugOverride(ledger.assignment(for: LocalDay(date: Date()), preference: settings.scripturePreference))
        reloadFromLedger()
        social.attach(ledger: ledger, library: library, settings: settings)

        NotificationCenter.default.addObserver(forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshToday() }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.refreshToday()
                await self?.notifications.refreshSchedule()
                await self?.social.refreshIfSignedIn()
            }
        }
    }

    var todayQuote: Quote? { library.quote(id: today.quoteID) }

    /// Recomputes the local day (time zone or date may have changed). Never rerolls a day.
    func refreshToday() {
        let a = Self.debugOverride(ledger.assignment(for: LocalDay(date: Date()), preference: settings.scripturePreference))
        if a != today { today = a }
        reloadFromLedger()
    }

    func reloadFromLedger() {
        let l = ledger.load()
        favorites = l.favorites
        history = l.orderedAssignments
        if let t = l.assignments[today.dayKey] { today = Self.debugOverride(t) }
    }

    /// Debug builds only: `BODH_FORCE_REVEAL=<RevealKind rawValue>` shows that reveal today, so a new
    /// animation can be checked on the simulator without waiting for its day. Never active in Release.
    /// Otherwise (and with `none`) every build uses the real daily assignment from AssignmentEngine:
    /// random, locked per date, no repeats until each cycle is used up.
    /// `-BODH_SET_TODAY_REVEAL <kind>` rewrites today's saved reveal once, keeping its quote.
    /// Debug builds only, one-off: `-BODH_SET_TODAY_REVEAL <kind>` rewrites today's saved reveal,
    /// keeping its quote (owner, 14 Dec 2026: today stays the Pichwai cow). Does nothing without it.
    static func applyRevealCorrection(ledger: LedgerStore, preference: ScripturePreference) {
        #if DEBUG
        guard let raw = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["BODH_SET_TODAY_REVEAL"] as? String,
              let kind = RevealKind(rawValue: raw) else { return }
        let today = LocalDay(date: Date())
        _ = ledger.assignment(for: today, preference: preference)
        ledger.setReveal(kind, dayKey: today.key)
        #endif
    }

    static func debugOverride(_ a: DailyAssignment) -> DailyAssignment {
        #if DEBUG
        // On a device, launch once with `-BODH_FORCE_REVEAL <kind>` (or `none` to clear; the old `random` value now does nothing); it is remembered.
        let defaults = UserDefaults.standard
        if let arg = defaults.volatileDomain(forName: UserDefaults.argumentDomain)["BODH_FORCE_REVEAL"] as? String {
            defaults.set(arg == "none" ? nil : arg, forKey: "BODH_FORCE_REVEAL_SAVED")
        }
        let raw = ProcessInfo.processInfo.environment["BODH_FORCE_REVEAL"] ?? defaults.string(forKey: "BODH_FORCE_REVEAL_SAVED")
        if let raw, let kind = RevealKind(rawValue: raw) {
            return DailyAssignment(dayKey: a.dayKey, quoteID: a.quoteID, reveal: kind, timeZoneID: a.timeZoneID,
                                   contentVersion: a.contentVersion, assignedAt: a.assignedAt, revealedAt: a.revealedAt)
        }
        #endif
        return a
    }

    func completeReveal() {
        guard !today.isRevealed else { return }
        ledger.markRevealed(dayKey: today.dayKey)
        reloadFromLedger()
        WidgetCenter.shared.reloadAllTimelines()
        Task { await social.publishTodayIfAllowed(today) }
    }

    func isFavorite(_ quoteID: String) -> Bool { favorites[quoteID] != nil }

    func toggleFavorite(_ quoteID: String) {
        let on = !isFavorite(quoteID)
        ledger.setFavorite(quoteID, on)
        haptics.tap()
        reloadFromLedger()
        Task { await social.syncFavorite(quoteID, on: on) }
    }

    func finishOnboarding() {
        settings.onboardingComplete = true
        onboardingComplete = true
    }

    func settingsChanged() {
        settingsRevision += 1
        WidgetCenter.shared.reloadAllTimelines()
        Task { await notifications.refreshSchedule() }
    }

    /// bodh://today, bodh://invite/<token>, https://<invite host>/i/<token>
    func handle(url: URL) {
        let parts = url.pathComponents.filter { $0 != "/" }
        if url.scheme == "bodh" {
            switch url.host {
            case "invite": if let t = parts.first { acceptInvite(token: t) }
            default: selectedTab = .today
            }
        } else if parts.count >= 2, parts[0] == "i" {
            acceptInvite(token: parts[1])
        }
    }

    private func acceptInvite(token: String) {
        pendingInviteToken = token
        selectedTab = .friends
    }
}
