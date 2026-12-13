import XCTest
@testable import RealWuhan

/// The bundled place data stores machine categories such as `food-street`.
/// Every UI surface must show the human label, and an unknown category must
/// still degrade to readable title case instead of leaking the hyphen.
final class PlaceCategoryTests: XCTestCase {
    func testHyphenatedCategoriesGetReadableLabels() {
        XCTAssertEqual(PlaceCategory.displayName("food-street"), "Food Streets")
        XCTAssertEqual(PlaceCategory.displayName("historic-street"), "Historic Streets")
        XCTAssertEqual(PlaceCategory.displayName("music-venue"), "Music Venues")
    }

    func testSimpleCategoriesArePluralised() {
        XCTAssertEqual(PlaceCategory.displayName("museum"), "Museums")
        XCTAssertEqual(PlaceCategory.displayName("park"), "Parks")
        XCTAssertEqual(PlaceCategory.displayName("campus"), "Campuses")
        XCTAssertEqual(PlaceCategory.displayName("shopping"), "Shopping")
    }

    func testUnknownCategoryFallsBackToTitleCase() {
        XCTAssertEqual(PlaceCategory.displayName("night-market"), "Night Market")
        XCTAssertEqual(PlaceCategory.displayName("MUSEUM"), "Museums")
    }
}
