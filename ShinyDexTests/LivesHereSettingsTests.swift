import XCTest
@testable import ShinyDex

final class LivesHereSettingsTests: XCTestCase {
    func test_autoTimeOfDay_followsTheHour_andAChosenTimeStays() {
        XCTAssertEqual((0..<24).map { LivesHereTimeOfDay.auto.resolve(atHour: $0) },
                       [.night, .night, .night, .night, .night, .dawn, .dawn, .dawn,
                        .day, .day, .day, .day, .day, .day, .day, .day, .day,
                        .dusk, .dusk, .dusk, .night, .night, .night, .night])
        XCTAssertEqual(LivesHereTimeOfDay.dusk.resolve(atHour: 12), .dusk)
    }

    func test_autoWeather_suitsTheGroundAndTime_andAChosenWeatherStays() {
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .snow, at: .day), .snow)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .volcanicAsh, at: .day), .ash)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .forestFloor, at: .night), .leaves)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .meadow, at: .night), .fireflies)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .meadow, at: .day), .clear)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .sand, at: .day), .sunshine)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .sand, at: .dusk), .clear)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .desert, at: .night), .sandstorm)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .caveFloor, at: .day), .fog)
        XCTAssertEqual(LivesHereWeather.auto.resolve(on: .paving, at: .day), .clear)
        XCTAssertEqual(LivesHereWeather.rain.resolve(on: .snow, at: .night), .rain)
    }

    func test_onlyRoughWeatherSlowsWalking() {
        XCTAssertEqual(LivesHereWeather.allCases.filter { $0.slowsWalking }, [.rain, .snow, .ash, .sandstorm])
    }

}
