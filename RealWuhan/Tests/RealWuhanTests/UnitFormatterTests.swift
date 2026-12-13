import XCTest
@testable import RealWuhan

final class UnitFormatterTests: XCTestCase {
    func testMetricDistance() {
        XCTAssertEqual(UnitFormatter.distance(meters: 320, imperial: false), "320 m")
        XCTAssertEqual(UnitFormatter.distance(meters: 1_240, imperial: false), "1.2 km")
    }

    func testImperialDistance() {
        XCTAssertEqual(UnitFormatter.distance(meters: 100, imperial: true), "328 ft")
        XCTAssertEqual(UnitFormatter.distance(meters: 1_609.344, imperial: true), "1.0 mi")
    }

    func testTemperatureRangeFollowsLocaleScale() {
        let raw = "10°C - 25°C (50°F - 77°F)"
        XCTAssertEqual(UnitFormatter.temperatureRange(raw, imperial: false), raw)
        XCTAssertEqual(
            UnitFormatter.temperatureRange(raw, imperial: true),
            "50°F - 77°F (10°C - 25°C)"
        )
    }

    func testTemperatureRangeFallsBackForUnexpectedText() {
        XCTAssertEqual(UnitFormatter.temperatureRange("Mild all year", imperial: true), "Mild all year")
    }
}
