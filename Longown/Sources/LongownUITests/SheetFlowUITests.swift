import XCTest

/// Presentation-ownership regression tests: every `.sheet` has exactly one
/// presenter. Edit lives inside the detail sheet, paywall inside Settings / Add.
@MainActor
final class SheetFlowUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()
    }

    private func wait(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        element.waitForExistence(timeout: timeout) && element.isHittable
    }

    private func firstItemRow() -> XCUIElement? {
        app.buttons.allElementsBoundByIndex.first { $0.identifier.hasPrefix("item.row.") }
    }

    func testEditFromDetailSheet() throws {
        guard wait(app.buttons["items.add"]) else {
            XCTFail("Items list never appeared")
            return
        }
        guard let row = firstItemRow(), wait(row) else {
            XCTFail("Seeded item row missing")
            return
        }
        row.tap()

        let edit = app.buttons["detail.edit"]
        guard wait(edit) else {
            XCTFail("Detail Edit entry missing")
            return
        }
        edit.tap()

        let name = app.textFields["add.name"]
        guard wait(name) else {
            XCTFail("Edit sheet did not open from detail")
            return
        }
        XCTAssertNotEqual(name.value as? String, "", "Edit sheet should prefill the item name")

        app.buttons["Cancel"].tap()
        let closed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: name
        )
        guard XCTWaiter().wait(for: [closed], timeout: 5) == .completed else {
            XCTFail("Edit sheet did not dismiss")
            return
        }
        XCTAssertTrue(wait(edit), "Should return to detail after closing edit")
    }

    func testPaywallFromSettings() throws {
        let settings = app.buttons["tab.settings"]
        if settings.waitForExistence(timeout: 10) {
            settings.tap()
        } else {
            app.tabBars.buttons.element(boundBy: 2).tap()
        }

        let pro = app.buttons["settings.pro"]
        guard wait(pro) else {
            XCTFail("Pro entry missing in settings")
            return
        }
        pro.tap()

        guard app.buttons["paywall.buy"].waitForExistence(timeout: 10) else {
            XCTFail("Paywall did not present from Settings")
            return
        }
    }

    func testLockedProThemeRoutesToPaywall() throws {
        let settings = tabButton("tab.settings", fallbackIndex: 2)
        guard wait(settings) else {
            XCTFail("Settings tab missing")
            return
        }
        settings.tap()

        let themeButton = app.buttons["settings.theme"]
        guard wait(themeButton) else {
            XCTFail("Theme entry missing in settings")
            return
        }
        themeButton.tap()

        let proTheme = app.buttons["settings.theme.deepPurple"]
        guard wait(proTheme) else {
            XCTFail("Pro theme row missing")
            return
        }
        proTheme.tap()

        guard app.buttons["paywall.buy"].waitForExistence(timeout: 10) else {
            XCTFail("Locked Pro theme did not open paywall")
            return
        }
    }

    private func tabButton(_ id: String, fallbackIndex: Int) -> XCUIElement {
        let byID = app.buttons[id]
        if byID.exists { return byID }
        return app.tabBars.buttons.element(boundBy: fallbackIndex)
    }
}
