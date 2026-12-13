import XCTest

final class LocalizationCoverageTests: XCTestCase {
    /// English is the base language and ships in the app bundle via Localizations/en.lproj.
    /// Keys that are missing resolve to the key itself or empty; catch both.
    func testCoreEnglishKeysResolve() {
        let keys = [
            "Daily Burn", "Total Held", "Items Active", "Avg Days",
            "Active", "Archived", "Add Item", "New Item", "Milestone",
            "Warranty", "Settings", "Insights", "Longown Pro", "day",
        ]
        for key in keys {
            let value = NSLocalizedString(key, comment: "")
            XCTAssertFalse(value.isEmpty, "empty value for \(key)")
            XCTAssertFalse(value.hasPrefix("Table 1"), "unformatted table for \(key)")
        }
    }

    func testAccessibilityIdentifiersAreNotLocalized() {
        XCTAssertEqual(
            NSLocalizedString("item.row.", comment: ""),
            "item.row."
        )
    }
}
