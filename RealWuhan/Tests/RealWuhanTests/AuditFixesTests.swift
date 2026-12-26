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
        XCTAssertEqual(EmergencyContactsView.contactIconColor("pharmacy-chain"), DesignSystem.warmGreen)
        for id in ["us-consulate", "uk-consulate", "france-consulate"] {
            XCTAssertEqual(EmergencyContactsView.contactIconColor(id), DesignSystem.river, id)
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
    func testOfflineOpenURLDecisionBlocksAndReportsWhenOffline() {
        var blocked = false
        let decision = FormattingHelpers.offlineOpenURLDecision(isOffline: true) { blocked = true }
        XCTAssertTrue(blocked)
        XCTAssertEqual(decision, .block)
    }

    @MainActor
    func testOfflineOpenURLDecisionPassesThroughWhenOnline() {
        var blocked = false
        let decision = FormattingHelpers.offlineOpenURLDecision(isOffline: false) { blocked = true }
        XCTAssertFalse(blocked)
        XCTAssertEqual(decision, .passThrough)
    }
}
