import Foundation
import PickleCore
import UIKit

/// Passive check-ins: players usually look at their phone before, between and after games. Each time the
/// app comes to the foreground (or goes to the background) at a court we send one anonymous presence event;
/// the server verifies the location and stretches it into a visit, which yields session lengths and a live
/// "players here" count with no questions asked. Respects the player's "Share anonymous check-ins" setting.
@MainActor
final class PresenceService {
    private let location: LocationService
    private let visits: VisitService
    private let profile: ProfileRepository
    private let prefs: PreferencesStore
    private var lastSent: [String: Date] = [:]
    private let throttle: TimeInterval = 120

    init(location: LocationService, visits: VisitService, profile: ProfileRepository, prefs: PreferencesStore) {
        self.location = location
        self.visits = visits
        self.profile = profile
        self.prefs = prefs
    }

    func appBecameActive() {
        Task {
            let fix = location.isAuthorized ? await location.currentFix(timeout: 5) : nil
            let court = fix.flatMap { visits.facility(near: $0.point) }
            await profile.logEvent("app_open", facilityID: court?.id, props: [
                "at_court": .bool(court != nil), "has_location": .bool(fix != nil),
            ])
            if let court, let fix { send(.foreground, at: court, fix: fix) }
        }
    }

    func appMovedToBackground() {
        let fix = location.lastFix
        let court = visits.currentFacility ?? fix.flatMap { visits.facility(near: $0.point) }
        // Give iOS a moment to finish the request after the app leaves the screen.
        let task = BackgroundTask()
        task.id = UIApplication.shared.beginBackgroundTask(withName: "presence") { task.end() }
        Task {
            await profile.logEvent("app_background", facilityID: court?.id, props: [:])
            if let court, let fix { await sendNow(.background, at: court, fix: fix) }
            task.end()
        }
    }

    func arrived(at f: Facility) {
        guard let fix = location.lastFix else { return }
        send(.open, at: f, fix: fix)
    }

    func game(_ event: PresenceEvent, at f: Facility) {
        guard let fix = location.lastFix else { return }
        send(event, at: f, fix: fix)
    }

    private func send(_ event: PresenceEvent, at f: Facility, fix: LocationFix) {
        Task { await sendNow(event, at: f, fix: fix) }
    }

    private func sendNow(_ event: PresenceEvent, at f: Facility, fix: LocationFix) async {
        guard prefs.shareCheckins else { return }
        let key = "\(f.id)|\(event.rawValue)"
        if let last = lastSent[key], Date().timeIntervalSince(last) < throttle { return }
        lastSent[key] = Date()
        guard let result = try? await profile.recordPresence(facilityID: f.id, event: event, fix: fix), result.recorded else { return }
        await profile.logEvent("checkin", facilityID: f.id, props: [
            "event": .string(event.rawValue), "new_visit": .bool(result.newVisit ?? false),
        ])
    }
}

/// Holds a UIKit background-task id so the expiration handler and the completion path can both end it once.
@MainActor
private final class BackgroundTask {
    var id = UIBackgroundTaskIdentifier.invalid
    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
