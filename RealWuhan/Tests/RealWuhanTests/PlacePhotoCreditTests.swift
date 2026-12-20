import XCTest
@testable import RealWuhan

/// Both halves of the photo licence contract live in generated files, so they can
/// drift apart: a photograph that ships without an attribution line is a licence
/// breach, and an attribution line for a photograph that was deleted is a false
/// claim on the About screen.
final class PlacePhotoCreditTests: XCTestCase {
    func testManifestIsNotEmpty() {
        XCTAssertFalse(PlacePhotoCredits.all.isEmpty,
                       "PlacePhotoCredits came out empty — rerun scripts/fetch_place_photos.py")
    }

    func testEveryCreditedPhotoShipsAndCarriesAttribution() {
        var seen = Set<String>()
        for credit in PlacePhotoCredits.all {
            XCTAssertTrue(seen.insert(credit.placeID).inserted,
                          "\(credit.placeID) is credited twice")
            XCTAssertFalse(credit.fileTitle.isEmpty, "\(credit.placeID) has no Commons file title")
            XCTAssertFalse(credit.author.isEmpty, "\(credit.placeID) has no author to attribute")
            XCTAssertFalse(credit.license.isEmpty, "\(credit.placeID) has no licence recorded")
            XCTAssertNotNil(credit.url, "\(credit.placeID) has no file page to link")

            let asset = "rw-place-" + credit.placeID.replacingOccurrences(of: "place-", with: "")
            XCTAssertTrue(DesignSystem.hasPackArt(asset),
                          "\(credit.placeID) is credited as «\(credit.fileTitle)» but \(asset) is not in the catalog")
        }
    }
}
