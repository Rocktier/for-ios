import XCTest
@testable import RealWuhan

final class TripTemplateTests: XCTestCase {
    func testTemplatesAreWellFormed() {
        XCTAssertFalse(TripTemplate.all.isEmpty)
        for template in TripTemplate.all {
            XCTAssertFalse(template.name.isEmpty)
            XCTAssertFalse(template.days.isEmpty)
            for day in template.days {
                XCTAssertFalse(day.isEmpty, "\(template.id) has an empty day")
                for stop in day {
                    XCTAssertTrue(stop.placeId.hasPrefix("place-"))
                    XCTAssertFalse(stop.title.isEmpty)
                }
            }
        }
    }

    func testTemplateIdsAndStopsAreUnique() {
        let ids = TripTemplate.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)

        for template in TripTemplate.all {
            let placeIds = template.days.flatMap { $0.map(\.placeId) }
            XCTAssertEqual(Set(placeIds).count, placeIds.count, "\(template.id) repeats a place")
        }
    }
}
