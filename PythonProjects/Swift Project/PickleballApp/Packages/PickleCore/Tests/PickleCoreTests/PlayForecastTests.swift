import XCTest
@testable import PickleCore

final class PlayForecastTests: XCTestCase {
    func testVerdictPriorities() {
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 70, windMph: 3, gustMph: nil, precipitationChance: 0, isDaylight: true).0, .great)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 70, windMph: 3, gustMph: nil, precipitationChance: 0, isDaylight: false).0, .dark)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 70, windMph: 3, gustMph: nil, precipitationChance: 0.7, isDaylight: true).0, .rain)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 70, windMph: 25, gustMph: 35, precipitationChance: 0, isDaylight: true).0, .windy)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 99, windMph: 3, gustMph: nil, precipitationChance: 0, isDaylight: true).0, .hot)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 34, windMph: 3, gustMph: nil, precipitationChance: 0, isDaylight: true).0, .cold)
        XCTAssertEqual(PlayForecast.verdict(temperatureF: 45, windMph: 3, gustMph: nil, precipitationChance: 0, isDaylight: true).0, .good)
    }

    func testHoursStartAtCurrentHourAndBestWindowPicksLongestPlayableRun() {
        let base = Calendar.current.dateInterval(of: .hour, for: Date())!.start
        func h(_ i: Int, wind: Double = 3, rain: Double = 0, day: Bool = true) -> HourlyWeather {
            HourlyWeather(date: base.addingTimeInterval(Double(i) * 3600), temperatureF: 70, windMph: wind, precipitationChance: rain, isDaylight: day)
        }
        let w = WeatherConditions(temperatureF: 70, windMph: 3, hourly: [h(-2), h(0, rain: 0.8), h(1), h(2), h(3, wind: 25), h(4), h(5), h(6), h(7, day: false)])
        let hours = PlayForecast.hours(w, from: base.addingTimeInterval(600))
        XCTAssertEqual(hours.first?.date, base, "past hours are dropped")
        XCTAssertEqual(hours.first?.verdict, .rain)
        let best = PlayForecast.bestWindow(hours)
        XCTAssertEqual(best?.start, base.addingTimeInterval(4 * 3600), "3-hour run beats 2-hour run")
        XCTAssertEqual(best?.end, base.addingTimeInterval(7 * 3600))
        XCTAssertNil(PlayForecast.bestWindow(PlayForecast.hours(WeatherConditions(temperatureF: 70, windMph: 3, hourly: [h(0, day: false)]), from: base)))
    }
}
