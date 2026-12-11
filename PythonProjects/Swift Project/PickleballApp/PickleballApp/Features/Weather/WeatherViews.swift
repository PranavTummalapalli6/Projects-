import PickleCore
import SwiftUI
import WeatherKit

extension PlayVerdict {
    func symbol(daylight: Bool = true) -> String {
        switch self {
        case .great: daylight ? "sun.max.fill" : "moon.stars.fill"
        case .good: daylight ? "cloud.sun.fill" : "cloud.moon.fill"
        case .windy: "wind"
        case .rain: "cloud.rain.fill"
        case .hot: "thermometer.sun.fill"
        case .cold: "thermometer.snowflake"
        case .dark: "moon.fill"
        }
    }

    var tint: Color {
        switch self {
        case .great, .good: Theme.available
        case .windy, .hot, .cold: Theme.moderate
        case .rain: Theme.busy
        case .dark: .secondary
        }
    }
}

/// Loads weather for a point through the shared, cached `ConditionsService` (15 min per ~5 km cell).
@MainActor
private func loadWeather(_ env: AppEnvironment, at point: GeoPoint?) async -> WeatherConditions? {
    guard let point else { return nil }
    return await env.recommendationService.conditions.conditions(at: point)
}

/// Always-visible weather on the map: temperature, wind, rain chance and whether it's good for play.
struct WeatherChip: View {
    let point: GeoPoint?
    let onTap: (WeatherConditions) -> Void
    @Environment(AppEnvironment.self) private var env
    @State private var weather: WeatherConditions?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if let w = weather {
                let now = PlayForecast.now(w)
                Button { onTap(w) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: now.verdict.symbol(daylight: w.isDaylight)).symbolRenderingMode(.multicolor)
                        Text("\(Int(w.temperatureF.rounded()))°").font(.subheadline.weight(.bold)).monospacedDigit()
                        Text("·").foregroundStyle(.secondary)
                        Image(systemName: "wind").font(.caption).foregroundStyle(.secondary)
                        Text("\(Int(now.windMph.rounded())) mph").font(.footnote.weight(.semibold)).monospacedDigit()
                        if w.precipitationChance >= 0.2 {
                            Image(systemName: "drop.fill").font(.caption).foregroundStyle(Theme.accent)
                            Text("\(Int((w.precipitationChance * 100).rounded()))%").font(.footnote.weight(.semibold)).monospacedDigit()
                        }
                        Text(now.verdict.displayName).font(.footnote.weight(.bold)).foregroundStyle(now.verdict.tint)
                        Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Weather: \(Int(w.temperatureF.rounded())) degrees, wind \(Int(now.windMph.rounded())) miles per hour, \(now.verdict.displayName) for play. Show hourly forecast.")
                .accessibilityIdentifier("weatherChip")
            } else if failed {
                Button { attempt += 1 } label: {
                    Label("Weather unavailable · Retry", systemImage: "cloud.slash")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("weatherChipRetry")
            } else if point != nil {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Weather…").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
            } else {
                // An empty view never runs `.task`, so keep a zero-size placeholder until there's a place to look up.
                Color.clear.frame(width: 0, height: 0)
            }
        }
        .task(id: "\(point.map(ConditionsService.cellKey) ?? "-")#\(attempt)") {
            guard point != nil else { return }
            failed = false
            let w = await loadWeather(env, at: point)
            if Task.isCancelled { return }
            weather = w ?? weather
            failed = weather == nil
        }
    }
}

/// Compact weather row for a court's card; opens the hourly forecast.
struct CourtWeatherRow: View {
    let facility: Facility
    let onTap: (WeatherConditions) -> Void
    @Environment(AppEnvironment.self) private var env
    @State private var weather: WeatherConditions?

    var body: some View {
        Group {
            if facility.indoorOutdoor == .indoor {
                Pill(text: "Indoor — weather-proof", symbol: "building.2.fill", tint: .secondary)
            } else if let w = weather {
                let now = PlayForecast.now(w)
                let window = PlayForecast.bestWindow(PlayForecast.hours(w))
                Button { onTap(w) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: now.verdict.symbol(daylight: w.isDaylight)).symbolRenderingMode(.multicolor).font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(Int(w.temperatureF.rounded()))° · Wind \(Int(now.windMph.rounded())) mph · Rain \(Int((w.precipitationChance * 100).rounded()))%")
                                .font(.subheadline.weight(.semibold)).monospacedDigit()
                            Text(window.map { "\(now.verdict.displayName) now · Best \(Format.timeRange($0.start, $0.end))" }
                                 ?? "\(now.verdict.displayName) now · No good outdoor hours soon")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text("Hourly").font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("courtWeather")
            } else {
                Color.clear.frame(width: 0, height: 0)
            }
        }
        .task(id: facility.id) { if facility.indoorOutdoor != .indoor { weather = await loadWeather(env, at: facility.coordinate) } }
    }
}

/// Hourly "when should I play?" view: now, the best window, and the next 12 hours rated for play.
struct WeatherSheet: View {
    let title: String
    let weather: WeatherConditions
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let now = PlayForecast.now(weather)
        let hours = PlayForecast.hours(weather)
        let window = PlayForecast.bestWindow(hours)
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        Image(systemName: now.verdict.symbol(daylight: weather.isDaylight)).symbolRenderingMode(.multicolor)
                            .font(.system(size: 44))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(Int(weather.temperatureF.rounded()))°").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                            Text("\(now.verdict.displayName) for play right now").font(.headline).foregroundStyle(now.verdict.tint)
                            if let s = weather.summary { Text(s).font(.subheadline).foregroundStyle(.secondary) }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let feels = weather.apparentTemperatureF { LabeledContent("Feels like", value: "\(Int(feels.rounded()))°") }
                    LabeledContent("Wind", value: windText(now.windMph, gust: weather.gustMph))
                    LabeledContent("Rain chance (next hour)", value: "\(Int((weather.precipitationChance * 100).rounded()))%")
                    if weather.precipitationLast3hMm >= 0.5 {
                        Label("It rained recently — courts may still be wet", systemImage: "drop.triangle").foregroundStyle(Theme.moderate)
                    }
                }
                Section("Best time to play") {
                    if let window {
                        Label("\(Format.timeRange(window.start, window.end)) · \(window.verdict.displayName)", systemImage: "checkmark.seal.fill")
                            .font(.headline).foregroundStyle(Theme.available)
                    } else {
                        Label("No good outdoor hours in the next 12 hours. Try an indoor court.", systemImage: "building.2")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Next 12 hours") {
                    ForEach(hours) { h in
                        HStack(spacing: 12) {
                            Text(h.date == hours.first?.date ? "Now" : h.date.formatted(.dateTime.hour()))
                                .font(.subheadline.weight(.semibold)).frame(width: 52, alignment: .leading)
                            Image(systemName: h.verdict.symbol(daylight: h.isDaylight)).symbolRenderingMode(.multicolor).frame(width: 26)
                            Text("\(Int(h.temperatureF.rounded()))°").monospacedDigit().frame(width: 40, alignment: .leading)
                            Text("\(Int(h.windMph.rounded())) mph").font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                                .frame(width: 56, alignment: .leading)
                            Text(h.precipitationChance >= 0.1 ? "\(Int((h.precipitationChance * 100).rounded()))%" : "")
                                .font(.footnote).foregroundStyle(Theme.accent).monospacedDigit().frame(width: 38, alignment: .leading)
                            Spacer(minLength: 0)
                            Text(h.verdict.displayName).font(.footnote.weight(.semibold)).foregroundStyle(h.verdict.tint)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if hours.isEmpty { Text("Hourly forecast unavailable right now.").foregroundStyle(.secondary) }
                }
                Section { WeatherAttribution(source: weather.source) }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func windText(_ mph: Double, gust: Double?) -> String {
        var t = "\(Int(mph.rounded())) mph"
        if let gust, gust > mph + 3 { t += ", gusts \(Int(gust.rounded()))" }
        return t
    }
}

/// Attribution required by WeatherKit (Apple Weather mark + legal link) and by Open-Meteo's CC BY licence.
struct WeatherAttribution: View {
    let source: String?
    @Environment(\.colorScheme) private var scheme
    @State private var mark: URL?
    @State private var legal: URL?

    var body: some View {
        switch source {
        case "apple":
            HStack(spacing: 10) {
                AsyncImage(url: mark) { $0.resizable().scaledToFit() } placeholder: { Text("\u{F8FF} Weather").font(.caption) }
                    .frame(height: 12)
                    .accessibilityLabel("Apple Weather")
                if let legal { Link("Other data sources", destination: legal).font(.caption) }
            }
            .task(id: scheme) {
                guard let a = try? await WeatherService.shared.attribution else { return }
                mark = scheme == .dark ? a.combinedMarkDarkURL : a.combinedMarkLightURL
                legal = a.legalPageURL
            }
        case "open-meteo":
            Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!).font(.caption)
        default:
            EmptyView()
        }
    }
}

/// Lets a `WeatherConditions` drive `.sheet(item:)`.
struct IdentifiedWeather: Identifiable {
    let weather: WeatherConditions
    var id: Date { weather.observedAt }
}
