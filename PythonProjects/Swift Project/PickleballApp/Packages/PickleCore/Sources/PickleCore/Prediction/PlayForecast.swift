import Foundation

/// How good an hour is for outdoor pickleball, in plain words. Same thresholds as `WeatherAssessor`.
public enum PlayVerdict: String, Hashable, Sendable {
    case great, good, windy, rain, hot, cold, dark

    public var displayName: String {
        switch self {
        case .great: "Great"
        case .good: "Good"
        case .windy: "Windy"
        case .rain: "Rain likely"
        case .hot: "Very hot"
        case .cold: "Cold"
        case .dark: "Dark"
        }
    }

    public var isPlayable: Bool { self == .great || self == .good }
}

public struct HourPlay: Hashable, Sendable, Identifiable {
    public var date: Date
    public var temperatureF: Double
    public var windMph: Double            // effective (gusts weighted in)
    public var precipitationChance: Double
    public var isDaylight: Bool
    public var verdict: PlayVerdict
    public var id: Date { date }
}

public struct PlayWindow: Hashable, Sendable {
    public var start: Date
    public var end: Date                  // end of the last good hour
    public var verdict: PlayVerdict       // best verdict inside the window
}

public enum PlayForecast {
    public static func verdict(temperatureF: Double, apparentF: Double? = nil, windMph: Double, gustMph: Double?,
                               precipitationChance: Double, isDaylight: Bool,
                               config: PredictionConfig = .default) -> (PlayVerdict, Double) {
        let (cat, eff) = WeatherAssessor.windCategory(windMph: windMph, gustMph: gustMph, thresholds: config.wind)
        let v: PlayVerdict
        if !isDaylight { v = .dark }
        else if precipitationChance >= 0.5 { v = .rain }
        else if cat == .windy || cat == .veryWindy { v = .windy }
        else if (apparentF ?? temperatureF) >= 95 { v = .hot }
        else if temperatureF <= 38 { v = .cold }
        else if cat == .breezy || precipitationChance >= 0.3 || temperatureF < 50 || (apparentF ?? temperatureF) > 88 { v = .good }
        else { v = .great }
        return (v, eff)
    }

    public static func now(_ w: WeatherConditions, config: PredictionConfig = .default) -> HourPlay {
        let (v, eff) = verdict(temperatureF: w.temperatureF, apparentF: w.apparentTemperatureF, windMph: w.windMph,
                               gustMph: w.gustMph, precipitationChance: w.precipitationChance, isDaylight: w.isDaylight, config: config)
        return HourPlay(date: w.observedAt, temperatureF: w.temperatureF, windMph: eff, precipitationChance: w.precipitationChance,
                        isDaylight: w.isDaylight, verdict: v)
    }

    /// The next `count` hours starting with the current hour.
    public static func hours(_ w: WeatherConditions, from now: Date = Date(), count: Int = 12,
                             config: PredictionConfig = .default) -> [HourPlay] {
        let startOfHour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        return w.hourly.filter { $0.date >= startOfHour }.sorted { $0.date < $1.date }.prefix(count).map { h in
            let (v, eff) = verdict(temperatureF: h.temperatureF, windMph: h.windMph, gustMph: h.gustMph,
                                   precipitationChance: h.precipitationChance, isDaylight: h.isDaylight, config: config)
            return HourPlay(date: h.date, temperatureF: h.temperatureF, windMph: eff, precipitationChance: h.precipitationChance,
                            isDaylight: h.isDaylight, verdict: v)
        }
    }

    /// The longest run of playable hours (ties: the earliest, preferring runs that contain a "great" hour).
    public static func bestWindow(_ hours: [HourPlay]) -> PlayWindow? {
        var best: (range: Range<Int>, great: Bool)?
        var i = 0
        while i < hours.count {
            guard hours[i].verdict.isPlayable else { i += 1; continue }
            var j = i
            while j < hours.count, hours[j].verdict.isPlayable,
                  j == i || hours[j].date.timeIntervalSince(hours[j - 1].date) <= 3_700 { j += 1 }
            let great = hours[i..<j].contains { $0.verdict == .great }
            if let b = best {
                if (j - i) > b.range.count || ((j - i) == b.range.count && great && !b.great) { best = (i..<j, great) }
            } else {
                best = (i..<j, great)
            }
            i = j
        }
        guard let b = best else { return nil }
        return PlayWindow(start: hours[b.range.lowerBound].date,
                          end: hours[b.range.upperBound - 1].date.addingTimeInterval(3_600),
                          verdict: b.great ? .great : .good)
    }
}
