import UserNotifications
import BodhKit

/// Local daily reminders. No push service is used.
///
/// - Reminder-only mode (default): one repeating calendar trigger, identifier `bodh.daily`.
///   iOS fires it at the chosen local time every day, across time-zone and DST changes.
/// - Show-the-quote mode: one request per day for the next 30 days (iOS keeps at most 64
///   pending requests per app), each carrying that day's quote. The schedule is topped up
///   whenever the app becomes active. If the app is not opened for 30 days, reminders stop
///   until it is opened again (documented limitation).
@MainActor
final class NotificationService {
    static let repeatingID = "bodh.daily"
    static let dayPrefix = "bodh.day."
    static let rollingDays = 30

    private let settings: SharedSettings
    private let ledger: LedgerStore
    private let library: QuoteLibrary
    private let center = UNUserNotificationCenter.current()

    init(settings: SharedSettings, ledger: LedgerStore, library: QuoteLibrary) {
        self.settings = settings; self.ledger = ledger; self.library = library
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Asks only after the person has chosen a time. Returns whether reminders can be delivered.
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Removes and re-adds Bodh's requests to match the current settings. Idempotent, so
    /// duplicates cannot accumulate.
    func refreshSchedule(now: Date = Date()) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("bodh.") }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard settings.remindersEnabled else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        for r in Self.makeRequests(settings: settings, ledger: ledger, library: library, now: now) {
            try? await center.add(r)
        }
    }

    /// Pure function so tests can check limits, identifiers and content without the system.
    static func makeRequests(settings: SharedSettings, ledger: LedgerStore, library: QuoteLibrary, now: Date,
                             timeZone: TimeZone = .current) -> [UNNotificationRequest] {
        let hour = settings.reminderMinutes / 60, minute = settings.reminderMinutes % 60
        switch settings.notificationContent {
        case .reminderOnly:
            let content = UNMutableNotificationContent()
            content.title = "Bodh"
            content.body = "Today's wisdom is waiting for you."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
            return [UNNotificationRequest(identifier: repeatingID, content: content, trigger: trigger)]
        case .showQuote:
            let today = LocalDay(date: now, timeZone: timeZone)
            let days = ledger.projectedAssignments(from: today, count: rollingDays, timeZone: timeZone,
                                                   preference: settings.scripturePreference, now: now)
            var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
            return days.compactMap { a in
                let d = a.day
                guard let fire = cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: hour, minute: minute)),
                      fire > now, let q = library.quote(id: a.quoteID) else { return nil }
                let content = UNMutableNotificationContent()
                content.title = "Today's wisdom"
                content.body = "“\(q.shortText)” — \(q.compactCitation)"
                content.sound = .default
                let comps = DateComponents(year: d.year, month: d.month, day: d.day, hour: hour, minute: minute)
                return UNNotificationRequest(identifier: dayPrefix + d.key, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            }
        }
    }
}
