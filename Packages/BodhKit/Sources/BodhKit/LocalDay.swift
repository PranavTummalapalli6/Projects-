import Foundation

/// A calendar day in the person's local time zone, e.g. "2026-12-12".
/// Built from calendar components (never by adding 86,400 seconds), so DST and
/// time-zone changes cannot skip or repeat a day.
public struct LocalDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int, month: Int, day: Int

    public init(year: Int, month: Int, day: Int) { self.year = year; self.month = month; self.day = day }

    public init(date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public init?(key: String) {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        self.init(year: p[0], month: p[1], day: p[2])
    }

    public var key: String { String(format: "%04d-%02d-%02d", year, month, day) }
    public var description: String { key }

    /// Start of this day (local midnight) in the given zone.
    public func startDate(in timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        return cal.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int) -> LocalDay {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let d = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        return LocalDay(date: cal.date(byAdding: .day, value: days, to: d)!, timeZone: cal.timeZone)
    }

    public static func < (l: LocalDay, r: LocalDay) -> Bool { (l.year, l.month, l.day) < (r.year, r.month, r.day) }

    public func formatted(_ style: Date.FormatStyle = .dateTime.weekday(.wide).month(.wide).day()) -> String {
        startDate(in: .current).formatted(style)
    }
}
