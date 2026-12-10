import Foundation

public enum EligibilityStatus: Int, Hashable, Sendable, Comparable {
    /// Can realistically play.
    case eligible = 0
    /// Exists and is open, but access rules probably exclude this user.
    case restricted
    /// Not playable right now (closed, blackout, unplayable surface, closure reports).
    case unavailable
    public static func < (l: Self, r: Self) -> Bool { l.rawValue < r.rawValue }
}

public struct Eligibility: Hashable, Sendable {
    public var status: EligibilityStatus
    /// Primary human-readable reason when not eligible, e.g. "Tournament — public play unavailable until 6 PM".
    public var reason: String?
    public var until: Date?
    /// Soft warnings that don't exclude (unconfirmed closure report, damp courts, rain likely...).
    public var warnings: [String]
    /// What kind of issue it is, for map status icons.
    public var issue: FacilityIssue?

    public static let ok = Eligibility(status: .eligible, reason: nil, until: nil, warnings: [], issue: nil)
}

public enum FacilityIssue: String, Hashable, Sendable {
    case closedHours, blackout, closureReported, temporarilyClosed, surface, dark, accessRestricted, noCourts, permanentlyClosed
}

public struct EligibilityEvaluator: Sendable {
    /// Surface reports older than this are ignored.
    public var surfaceReportMaxAgeMinutes: Double = 180
    /// Negative override needs this confidence (or ≥2 reports) to exclude rather than warn.
    public var negativeOverrideExcludeConfidence: Double = 0.6

    public init() {}

    public func evaluate(_ f: Facility, now: Date, prefs: UserPreferences, weather: WeatherAssessment?,
                         usableCourts: Int?, timeFormatter: (Date) -> String = EligibilityEvaluator.defaultTime) -> Eligibility {
        var warnings: [String] = []

        if f.existenceStatus == .closed || f.existenceStatus == .rejected {
            return Eligibility(status: .unavailable, reason: "Confirmed closed", until: nil, warnings: [], issue: .permanentlyClosed)
        }

        // Blackouts: confirmed whole-facility blackouts override everything else.
        for b in f.blackouts where b.isActive(at: now) {
            if b.isConfirmed && b.courtsAffected == nil {
                let reason = "\(b.reason.displayName) — public play unavailable until \(timeFormatter(b.endAt))"
                return Eligibility(status: .unavailable, reason: reason, until: b.endAt, warnings: [], issue: .blackout)
            } else if !b.isConfirmed {
                warnings.append("\(b.reason.displayName) reported (unconfirmed)")
            }
        }

        // Negative operational reports propagate fast: credible → exclude, single → warn.
        let negatives = f.overrides.filter { $0.kind.isNegative && $0.isActive(at: now) }
        if let strongest = negatives.max(by: { $0.confidence < $1.confidence }) {
            let credible = strongest.verified || strongest.confidence >= negativeOverrideExcludeConfidence || strongest.reportCount >= 2
            if credible {
                let reason = strongest.reportCount >= 2 && !strongest.verified
                    ? "Multiple recent reports: \(strongest.kind.displayName.lowercased())"
                    : strongest.kind.displayName
                let issue: FacilityIssue = strongest.kind == .unsafeSurface ? .surface : .temporarilyClosed
                return Eligibility(status: .unavailable, reason: reason, until: strongest.expiresAt, warnings: warnings, issue: issue)
            }
            warnings.append(strongest.kind.displayName)
        }

        // Hours.
        if let openState = Self.openState(f, at: now), !openState.isOpen {
            let reason = openState.nextOpen.map { "Closed — opens \(timeFormatter($0))" } ?? "Closed now"
            return Eligibility(status: .unavailable, reason: reason, until: openState.nextOpen, warnings: warnings, issue: .closedHours)
        }

        // Daylight-based park hours (e.g. "dawn to dusk" by ordinance); fixed hours above take precedence.
        if f.hours.isEmpty, let d = Self.daylightState(f, at: now) {
            if !d.isOpen {
                let reason = d.nextOpen.map { "Park closed — opens at \(d.opensAtLabel) (~\(timeFormatter($0)))" } ?? "Park closed (\(d.ruleLabel))"
                return Eligibility(status: .unavailable, reason: reason, until: d.nextOpen, warnings: warnings, issue: .closedHours)
            }
            if d.afterDarkLitOnly {
                warnings.append("After dusk — lighted courts only")
            } else if let close = d.closesAt, close.timeIntervalSince(now) <= 3600 {
                warnings.append("Park closes at \(d.closesAtLabel) (~\(timeFormatter(close)))")
            }
        }

        // Darkness at outdoor courts, computed from the sun's position (works offline, no weather needed).
        let isDark = weather?.isDark == true || SolarCalculator.isDark(at: now, point: f.coordinate, timeZone: Self.timeZone(f))
        if f.indoorOutdoor != .indoor, isDark {
            if f.hasLights == false {
                return Eligibility(status: .unavailable, reason: "Dark — no court lights", until: nil, warnings: warnings, issue: .dark)
            }
            if f.hasLights == nil { warnings.append("After dark — lights not confirmed") }
        }

        // Surface playability (recent direct observations beat forecasts).
        if let s = f.surface, s.ageMinutes <= surfaceReportMaxAgeMinutes {
            if s.condition.isUnplayable && s.confidence >= 0.4 {
                return Eligibility(status: .unavailable, reason: "Courts currently \(s.condition.displayName.lowercased())",
                                   until: nil, warnings: warnings, issue: .surface)
            }
            if s.condition.isDegraded { warnings.append("Surface: \(s.condition.displayName.lowercased())") }
        } else if let w = weather, f.indoorOutdoor != .indoor, w.rainLikely || w.recentRain {
            warnings.append(w.rainLikely ? "Rain likely — courts may be wet" : "Recent rain — courts may be damp")
        }

        if let usable = usableCourts, usable == 0 {
            return Eligibility(status: .unavailable, reason: "No courts set up for pickleball right now",
                               until: nil, warnings: warnings, issue: .noCourts)
        }

        // Access.
        if !f.access.accessType.isOpenToOrdinaryPlayers && !prefs.accessGrantedFacilityIDs.contains(f.id) {
            let reason = f.access.accessNotes?.isEmpty == false ? f.access.accessNotes! : f.access.accessType.displayName
            return Eligibility(status: .restricted, reason: reason, until: nil, warnings: warnings, issue: .accessRestricted)
        }
        if f.access.permitRequired == true { warnings.append("Permit required") }
        if f.access.reservationRequired == true { warnings.append("Reservation required") }

        return Eligibility(status: .eligible, reason: nil, until: nil, warnings: warnings, issue: nil)
    }

    public struct OpenState: Hashable, Sendable { public var isOpen: Bool; public var nextOpen: Date?; public var closesAt: Date? }

    /// Result of applying a daylight hours rule at a moment.
    public struct DaylightState: Hashable, Sendable {
        public var isOpen: Bool
        public var nextOpen: Date?
        public var closesAt: Date?
        /// Open only because lighted courts are exempt after dusk.
        public var afterDarkLitOnly: Bool
        public var rule: HoursRule
        public var opensAtLabel: String { rule == .sunriseToSunset ? "sunrise" : "dawn" }
        public var closesAtLabel: String { rule == .sunriseToSunset ? "sunset" : "dusk" }
        public var ruleLabel: String { rule.displayName }
    }

    static func timeZone(_ f: Facility) -> TimeZone { f.timeZone.flatMap(TimeZone.init(identifier:)) ?? .current }

    /// Opening window for a daylight rule on the local day of `date` (civil dawn/dusk, or sunrise/sunset).
    public static func daylightWindow(_ f: Facility, rule: HoursRule, on date: Date) -> (opens: Date, closes: Date)? {
        let t = SolarCalculator.times(on: date, at: f.coordinate, timeZone: timeZone(f))
        let pair = rule == .sunriseToSunset ? (t.sunrise, t.sunset) : (t.civilDawn, t.civilDusk)
        guard let o = pair.0, let c = pair.1 else { return nil }
        return (o, c)
    }

    /// nil when the facility has no daylight rule.
    public static func daylightState(_ f: Facility, at now: Date) -> DaylightState? {
        guard let rule = f.hoursRule, rule != .unknown, let today = daylightWindow(f, rule: rule, on: now) else { return nil }
        if now >= today.opens && now < today.closes {
            return DaylightState(isOpen: true, nextOpen: nil, closesAt: today.closes, afterDarkLitOnly: false, rule: rule)
        }
        if rule == .dawnToDuskExceptLit && f.hasLights == true {
            return DaylightState(isOpen: true, nextOpen: nil, closesAt: nil, afterDarkLitOnly: true, rule: rule)
        }
        var next = today.opens
        if now >= today.closes, let tomorrow = daylightWindow(f, rule: rule, on: now.addingTimeInterval(86400)) { next = tomorrow.opens }
        return DaylightState(isOpen: false, nextOpen: next, closesAt: nil, afterDarkLitOnly: false, rule: rule)
    }

    /// nil when hours are unknown.
    public static func openState(_ f: Facility, at now: Date) -> OpenState? {
        guard !f.hours.isEmpty else { return nil }
        let tz = f.timeZone.flatMap(TimeZone.init(identifier:)) ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let (dow, _) = TimeBuckets.bucket(for: now, timeZone: tz)
        let minute = TimeBuckets.minuteOfDay(for: now, timeZone: tz)
        let dayStart = cal.startOfDay(for: now)
        for h in f.hours where h.dayOfWeek == dow {
            if let o = h.opensMinutes, let c = h.closesMinutes, minute >= o, minute < c {
                return OpenState(isOpen: true, nextOpen: nil, closesAt: cal.date(byAdding: .minute, value: c, to: dayStart))
            }
        }
        // Find the next opening within 7 days.
        for offset in 0..<8 {
            let d = (dow + offset) % 7
            let opens = f.hours.filter { $0.dayOfWeek == d }.compactMap(\.opensMinutes).sorted()
            for o in opens where offset > 0 || o > minute {
                if let day = cal.date(byAdding: .day, value: offset, to: dayStart) {
                    return OpenState(isOpen: false, nextOpen: cal.date(byAdding: .minute, value: o, to: day), closesAt: nil)
                }
            }
        }
        return OpenState(isOpen: false, nextOpen: nil, closesAt: nil)
    }

    public static func defaultTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        let s = f.string(from: date)
        return s.replacingOccurrences(of: ":00", with: "")
    }
}
