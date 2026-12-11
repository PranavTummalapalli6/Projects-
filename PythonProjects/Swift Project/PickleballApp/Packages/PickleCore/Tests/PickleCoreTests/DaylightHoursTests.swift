import XCTest
@testable import PickleCore

final class SolarCalculatorTests: XCTestCase {
    let dc = GeoPoint(latitude: 38.9072, longitude: -77.0369)
    let ny = TimeZone(identifier: "America/New_York")!

    func local(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = ny
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func assertNear(_ a: Date?, _ b: Date, minutes: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let a else { return XCTFail("missing time", file: file, line: line) }
        XCTAssertLessThanOrEqual(abs(a.timeIntervalSince(b)) / 60, minutes, "\(a) vs \(b)", file: file, line: line)
    }

    /// Published values for Washington, DC (timeanddate.com / NOAA): June 21 sunrise 5:43, sunset 20:37 EDT;
    /// December 21 sunrise 7:23, sunset 16:49 EST.
    func testSunriseSunsetMatchPublishedTimes() {
        let june = SolarCalculator.times(on: local(2026, 6, 21, 12, 0), at: dc, timeZone: ny)
        assertNear(june.sunrise, local(2026, 6, 21, 5, 43), minutes: 3)
        assertNear(june.sunset, local(2026, 6, 21, 20, 37), minutes: 3)
        let dec = SolarCalculator.times(on: local(2026, 12, 21, 12, 0), at: dc, timeZone: ny)
        assertNear(dec.sunrise, local(2026, 12, 21, 7, 23), minutes: 3)
        assertNear(dec.sunset, local(2026, 12, 21, 16, 49), minutes: 3)
    }

    func testCivilTwilightBracketsSunriseAndSunset() {
        let t = SolarCalculator.times(on: local(2026, 12, 9, 12, 0), at: dc, timeZone: ny)
        let dawnGap = t.sunrise!.timeIntervalSince(t.civilDawn!) / 60, duskGap = t.civilDusk!.timeIntervalSince(t.sunset!) / 60
        XCTAssertTrue((25...35).contains(dawnGap), "dawn gap \(dawnGap)")
        XCTAssertTrue((25...35).contains(duskGap), "dusk gap \(duskGap)")
    }

    func testIsDark() {
        XCTAssertFalse(SolarCalculator.isDark(at: local(2026, 12, 9, 12, 0), point: dc, timeZone: ny))
        XCTAssertTrue(SolarCalculator.isDark(at: local(2026, 12, 9, 19, 0), point: dc, timeZone: ny))
        XCTAssertTrue(SolarCalculator.isDark(at: local(2026, 12, 9, 5, 30), point: dc, timeZone: ny))
    }
}

final class DaylightHoursRuleTests: XCTestCase {
    let ny = TimeZone(identifier: "America/New_York")!
    let engine = RecommendationEngine()

    func local(_ h: Int, _ m: Int = 0, day: Int = 9) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = ny
        return cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))!
    }

    func park(_ rule: HoursRule?, lights: Bool?) -> Facility {
        var f = Fixtures.facility(name: "Hanson")
        f.timeZone = "America/New_York"; f.hoursRule = rule; f.hasLights = lights
        return f
    }

    func eval(_ f: Facility, at d: Date) -> FacilityRecommendation {
        engine.evaluate(RecommendationInput(facility: f, travel: nil, weather: nil), prefs: .init(), now: d)
    }

    func testDawnToDuskParkClosedAfterDuskWithNextOpening() {
        let r = eval(park(.dawnToDusk, lights: true), at: local(20))
        XCTAssertEqual(r.eligibility.status, .unavailable)
        XCTAssertEqual(r.eligibility.issue, .closedHours)
        XCTAssertTrue(r.eligibility.reason!.hasPrefix("Park closed — opens at dawn"), r.eligibility.reason!)
        let until = r.eligibility.until!
        XCTAssertGreaterThan(until, local(6, day: 10)); XCTAssertLessThan(until, local(7, 30, day: 10))
    }

    func testLitCourtsStayOpenUnderLoudounStyleException() {
        let lit = eval(park(.dawnToDuskExceptLit, lights: true), at: local(20))
        XCTAssertEqual(lit.eligibility.status, .eligible)
        XCTAssertTrue(lit.warnings.contains("After dusk — lighted courts only"))
        let unknownLights = eval(park(.dawnToDuskExceptLit, lights: nil), at: local(20))
        XCTAssertEqual(unknownLights.eligibility.status, .unavailable, "can't claim lit-court exception without confirmed lights")
    }

    func testOpenDuringDayWithClosingSoonWarning() {
        XCTAssertEqual(eval(park(.dawnToDusk, lights: false), at: local(12)).eligibility.status, .eligible)
        let late = eval(park(.dawnToDusk, lights: true), at: local(16, 45))
        XCTAssertEqual(late.eligibility.status, .eligible)
        XCTAssertTrue(late.warnings.contains { $0.hasPrefix("Park closes at dusk") }, "\(late.warnings)")
    }

    func testFixedHoursOverrideDaylightRule() {
        var f = park(.dawnToDusk, lights: true)
        f.hours = (0..<7).map { FacilityHours(dayOfWeek: $0, opens: "06:00", closes: "23:00") }
        XCTAssertEqual(eval(f, at: local(20)).eligibility.status, .eligible)
    }

    func testDarkUnlitCourtWithoutWeatherIsUnavailableAndUnknownLightsWarns() {
        let unlit = eval(park(nil, lights: false), at: local(19))
        XCTAssertEqual(unlit.eligibility.reason, "Dark — no court lights")
        let unknown = eval(park(nil, lights: nil), at: local(19))
        XCTAssertEqual(unknown.eligibility.status, .eligible)
        XCTAssertTrue(unknown.warnings.contains("After dark — lights not confirmed"))
    }

    func testBestTimeOnlyListsSlotsWithinDaylightWindow() {
        let result = BestTimePlanner().plan(facility: park(.dawnToDusk, lights: false), now: local(12), weekBuckets: [], current: nil, weather: nil)
        XCTAssertFalse(result.slots.isEmpty)
        XCTAssertTrue(result.slots.allSatisfy { $0.start < local(18) }, "no slots well after dusk")
        let lit = BestTimePlanner().plan(facility: park(.dawnToDuskExceptLit, lights: true), now: local(12), weekBuckets: [], current: nil, weather: nil)
        XCTAssertTrue(lit.slots.contains { $0.start >= local(19) }, "lit courts can be played after dusk")
    }
}

final class PresenceAndDifficultyTests: XCTestCase {
    func testCheckInsActAsOccupancyFloor() {
        let now = Fixtures.wednesdayEvening
        var f = Fixtures.facility(pickleball: 2)                       // 2 courts -> 8 players fill it
        let base = WaitPredictor().predict(facility: f, now: now)
        f.presence = PresenceSummary(players30m: 8)
        let p = WaitPredictor().predict(facility: f, now: now)
        XCTAssertGreaterThanOrEqual(p.occupancy, 1.0)
        XCTAssertGreaterThan(p.occupancy, base.occupancy)
        XCTAssertTrue(p.explanation.contains("8 Dinksy players checked in here in the last 30 min"))
        // A floor never lowers a busier estimate.
        f.presence = PresenceSummary(players30m: 1)
        f.live = LiveSignals(observations: [LiveObservation(ageMinutes: 2, status: .playersWaiting), LiveObservation(ageMinutes: 3, status: .playersWaiting)])
        XCTAssertGreaterThan(WaitPredictor().predict(facility: f, now: now).occupancy, 0.9)
    }

    func testCourtDifficultyLabels() {
        XCTAssertEqual(Fixtures.skill([(.beginner, 5), (.b25_30, 4)]).difficulty, .beginner)
        XCTAssertEqual(Fixtures.skill([(.b30_35, 5), (.b35_40, 5)]).difficulty, .intermediate)
        XCTAssertEqual(Fixtures.skill([(.b40_45, 5), (.b45plus, 5)]).difficulty, .advanced)
        XCTAssertNil(Fixtures.skill([(.b40_45, 2)], count: 2).difficulty, "too few observations")
    }
}

final class ServerPayloadDecodingTests: XCTestCase {
    /// Regression: production `facility_json` sends `presence.players_30m`; the snake-case decoder maps it to
    /// `players30M`, which made every nearby/search response fail to decode ("we received data we couldn't read").
    func testFacilityWithPresenceFromServerDecodes() throws {
        let json = """
        [{"id":"573fb661-e2cc-4fab-950e-17969351da4c","name":"Stratton Woods Park","latitude":38.94,"longitude":-77.38,
          "time_zone":"America/New_York","indoor_outdoor":"outdoor","court_type":"pickleball_lined_tennis",
          "existence_status":"verified","existence_confidence":0.8,"play_system":"unknown","default_pickleball_courts":2,
          "total_physical_courts":2,"hours":[],"blackouts":[],"overrides":[],"culture":[],"live":{"observations":[]},
          "presence":{"players_30m":3}}]
        """
        let list = try JSONCoding.decoder.decode([Facility].self, from: Data(json.utf8))
        XCTAssertEqual(list.first?.presence?.players30m, 3)
        let roundTrip = try JSONCoding.decoder.decode(PresenceSummary.self, from: JSONCoding.encoder.encode(PresenceSummary(players30m: 5)))
        XCTAssertEqual(roundTrip.players30m, 5)
    }
}
