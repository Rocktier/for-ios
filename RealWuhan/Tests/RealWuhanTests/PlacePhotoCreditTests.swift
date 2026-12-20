import XCTest
@testable import RealWuhan

/// Both halves of the photo licence contract live in generated files, so they can
/// drift apart: a photograph that ships without an attribution line is a licence
/// breach, and an attribution line for a photograph that was deleted is a false
/// claim on the About screen.
///
/// Rows split by kind. A `commons` row has to carry the attribution the licence
/// demands; a `web` row has to carry the provenance note, because the app cannot
/// claim a licence it never saw.
final class PlacePhotoCreditTests: XCTestCase {
    func testManifestIsNotEmpty() {
        XCTAssertFalse(PlacePhotoCredits.all.isEmpty,
                       "PlacePhotoCredits came out empty — rerun scripts/fetch_place_photos.py")
    }

    func testEveryCreditedPhotoShips() {
        var seen = Set<String>()
        for credit in PlacePhotoCredits.all {
            XCTAssertTrue(seen.insert(credit.placeID).inserted,
                          "\(credit.placeID) is credited twice")
            XCTAssertFalse(credit.fileTitle.isEmpty, "\(credit.placeID) has no source file recorded")
            XCTAssertFalse(credit.license.isEmpty, "\(credit.placeID) has no licence recorded")

            let asset = "rw-place-" + credit.placeID.replacingOccurrences(of: "place-", with: "")
            XCTAssertTrue(DesignSystem.hasPackArt(asset),
                          "\(credit.placeID) is credited as «\(credit.fileTitle)» but \(asset) is not in the catalog")
        }
    }

    func testCommonsRowsCarryWhatTheLicenceRequires() {
        XCTAssertFalse(PlacePhotoCredits.commons.isEmpty, "no Commons photographs left in the manifest")
        for credit in PlacePhotoCredits.commons {
            XCTAssertFalse(credit.author.isEmpty, "\(credit.placeID) is a Commons file with no author to attribute")
            XCTAssertNotNil(credit.url, "\(credit.placeID) is a Commons file with no file page to link")
        }
    }

    /// A web-sourced row must not dress itself up as licensed material: no file page,
    /// and the About screen needs the place name plus what was actually observed in
    /// the file, which is the only thing telling a user these are not our photographs.
    func testWebSourcedRowsDeclareTheirProvenance() {
        for credit in PlacePhotoCredits.webSourced {
            XCTAssertTrue(credit.sourceURL.isEmpty,
                          "\(credit.placeID) is labelled web-sourced but links to «\(credit.sourceURL)»")
            XCTAssertFalse(credit.note.isEmpty, "\(credit.placeID) has no provenance note to show")
            XCTAssertFalse(credit.placeName.isEmpty, "\(credit.placeID) cannot name the place it photographs")
        }
    }
}
