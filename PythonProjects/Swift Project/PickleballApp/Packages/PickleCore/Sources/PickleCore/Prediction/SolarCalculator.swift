import Foundation

/// Offline sunrise/sunset and civil dawn/dusk (NOAA "Almanac for Computers" algorithm, ~1–2 min accuracy
/// at mid-latitudes). Used for daylight-based park hours and darkness at unlit courts, with no network.
public enum SolarCalculator {
    public enum Event { case sunrise, sunset, civilDawn, civilDusk }

    public struct DayTimes: Hashable, Sendable {
        public var civilDawn: Date?
        public var sunrise: Date?
        public var sunset: Date?
        public var civilDusk: Date?
    }

    /// Solar events for the local calendar day containing `date` in `timeZone`.
    public static func times(on date: Date, at p: GeoPoint, timeZone: TimeZone) -> DayTimes {
        DayTimes(civilDawn: event(.civilDawn, on: date, at: p, timeZone: timeZone),
                 sunrise: event(.sunrise, on: date, at: p, timeZone: timeZone),
                 sunset: event(.sunset, on: date, at: p, timeZone: timeZone),
                 civilDusk: event(.civilDusk, on: date, at: p, timeZone: timeZone))
    }

    /// nil when the event doesn't happen that day (polar day/night).
    public static func event(_ e: Event, on date: Date, at p: GeoPoint, timeZone: TimeZone) -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let dayStart = cal.startOfDay(for: date)
        guard let dayOfYear = cal.ordinality(of: .day, in: .year, for: dayStart),
              let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        let rising = e == .sunrise || e == .civilDawn
        let zenith = (e == .sunrise || e == .sunset) ? 90.833 : 96.0
        let rad = Double.pi / 180
        let lngHour = p.longitude / 15
        let t = Double(dayOfYear) + ((rising ? 6 : 18) - lngHour) / 24
        let m = 0.9856 * t - 3.289
        var l = m + 1.916 * sin(m * rad) + 0.020 * sin(2 * m * rad) + 282.634
        l = l.truncatingRemainder(dividingBy: 360); if l < 0 { l += 360 }
        var ra = atan(0.91764 * tan(l * rad)) / rad
        ra = ra.truncatingRemainder(dividingBy: 360); if ra < 0 { ra += 360 }
        ra += floor(l / 90) * 90 - floor(ra / 90) * 90
        ra /= 15
        let sinDec = 0.39782 * sin(l * rad)
        let cosDec = cos(asin(sinDec))
        let cosH = (cos(zenith * rad) - sinDec * sin(p.latitude * rad)) / (cosDec * cos(p.latitude * rad))
        guard cosH >= -1, cosH <= 1 else { return nil }
        let h = (rising ? 360 - acos(cosH) / rad : acos(cosH) / rad) / 15
        let localMeanTime = h + ra - 0.06571 * t - 6.622
        var ut = (localMeanTime - lngHour).truncatingRemainder(dividingBy: 24); if ut < 0 { ut += 24 }

        // `ut` is hours after UTC midnight; anchor it to the UTC day of the local date, then nudge into the local day.
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(identifier: "UTC")!
        let ymd = cal.dateComponents([.year, .month, .day], from: dayStart)
        guard let utcMidnight = utcCal.date(from: ymd) else { return nil }
        var result = utcMidnight.addingTimeInterval(ut * 3600)
        if result < dayStart { result.addTimeInterval(86400) }
        if result >= dayEnd { result.addTimeInterval(-86400) }
        return result
    }

    /// Whether it's dark (after civil dusk or before civil dawn) at `date`.
    public static func isDark(at date: Date, point p: GeoPoint, timeZone: TimeZone) -> Bool {
        let t = times(on: date, at: p, timeZone: timeZone)
        guard let dawn = t.civilDawn, let dusk = t.civilDusk else { return false }
        return date < dawn || date >= dusk
    }
}
