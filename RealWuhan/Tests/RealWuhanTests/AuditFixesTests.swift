import XCTest
import SwiftUI
@testable import RealWuhan

final class AuditFixesTests: XCTestCase {
    func testSOSVegetarianAndHalalAreSeparateCards() throws {
        let ids = SOSPhrase.all.map(\.id)
        XCTAssertTrue(ids.contains("vegetarian"))
        XCTAssertTrue(ids.contains("halal"))
        XCTAssertFalse(ids.contains("diet"))
        XCTAssertEqual(Set(ids).count, ids.count)

        let vegetarian = try XCTUnwrap(SOSPhrase.all.first { $0.id == "vegetarian" })
        let halal = try XCTUnwrap(SOSPhrase.all.first { $0.id == "halal" })
        XCTAssertTrue(vegetarian.chinese.contains("素"))
        XCTAssertFalse(vegetarian.chinese.contains("清真"))
        XCTAssertTrue(halal.chinese.contains("清真"))
        XCTAssertTrue(halal.english.localizedCaseInsensitiveContains("halal"))
        XCTAssertTrue(halal.spokenChinese.contains("清真"))
        XCTAssertTrue(halal.spokenChinese.contains("猪肉"))
        XCTAssertTrue(halal.spokenEnglish.localizedCaseInsensitiveContains("halal"))
        XCTAssertFalse(halal.spokenChinese.contains("素"))
    }

    @MainActor
    func testEmergencyContactIconColorsMatchActualIDs() {
        for id in ["wuhan-central", "tongji", "zhongnan"] {
            XCTAssertEqual(EmergencyContactsView.contactIconColor(id), DesignSystem.warmAmber, id)
        }
        XCTAssertEqual(EmergencyContactsView.contactIconColor("pharmacy-chain"), .green)
        for id in ["us-consulate", "uk-consulate", "france-consulate"] {
            XCTAssertEqual(EmergencyContactsView.contactIconColor(id), .blue, id)
        }
        for id in ["police", "ambulance", "fire"] {
            XCTAssertEqual(EmergencyContactsView.contactIconColor(id), DesignSystem.warmRed, id)
        }
        XCTAssertEqual(EmergencyContactsView.contactIconColor("traffic"), DesignSystem.accent)
    }

    @MainActor
    func testEmergencyContactsResolveEveryIconFamily() {
        let ids = EmergencyContacts.map(\.id)
        XCTAssertFalse(ids.contains("diet-unknown"))
        for id in ids where id.contains("hospital") {
            XCTFail("contact id \(id) no longer matches an icon family")
        }
        XCTAssertTrue(ids.contains(where: { EmergencyContactsView.contactIconColor($0) != DesignSystem.accent }))
    }

    @MainActor
    func testOfflineOpenURLActionBlocksAndReportsWhenOffline() throws {
        let url = try XCTUnwrap(URL(string: "https://commons.wikimedia.org/wiki/File:Example.jpg"))
        var blocked = false
        let action = FormattingHelpers.offlineOpenURLAction(isOffline: true) { blocked = true }
        let result = action(url)
        XCTAssertTrue(blocked)
        if case .handled = result {} else {
            XCTFail("offline action should handle the URL, got \(result)")
        }
    }

    @MainActor
    func testOfflineOpenURLActionPassesThroughWhenOnline() throws {
        let url = try XCTUnwrap(URL(string: "https://commons.wikimedia.org/wiki/File:Example.jpg"))
        var blocked = false
        let action = FormattingHelpers.offlineOpenURLAction(isOffline: false) { blocked = true }
        let result = action(url)
        XCTAssertFalse(blocked)
        if case .systemAction = result {} else {
            XCTFail("online action should pass to the system, got \(result)")
        }
    }
}
