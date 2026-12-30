import XCTest

/// Smoke coverage of the three main tabs before every release build.
@MainActor
final class SimulatorCoverageUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func tab(_ id: String, index: Int) -> XCUIElement {
        let byID = app.buttons[id]
        if byID.exists { return byID }
        return app.tabBars.buttons.element(boundBy: index)
    }

    func testAllTabsReachable() {
        app.launchArguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        for (identifier, index) in [("tab.items", 0), ("tab.insights", 1), ("tab.settings", 2)] {
            let element = tab(identifier, index: index)
            XCTAssertTrue(element.waitForExistence(timeout: 15), "\(identifier) missing; hierarchy: \(app.debugDescription)")
            XCTAssertTrue(element.isHittable, "\(identifier) not hittable")
            element.tap()
        }
        XCTAssertEqual(app.state, .runningForeground)
    }
}
