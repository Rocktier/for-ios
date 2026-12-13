import XCTest

/// Launch smoke test for CI: boots the app on an iOS simulator, verifies the
/// five top-level tabs render, walks through them, and opens Settings from the
/// Home toolbar. Screenshots are attached with `.keepAlways` so CI uploads them.
final class SmokeTests: XCTestCase {

    @MainActor
    func testLaunchAndAllTabsRender() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSkipLocationPrompt",
        ]
        app.launch()

        // Places asks for location on first appearance; dismiss the system alert
        // so it cannot swallow tab-bar taps.
        addUIInterruptionMonitor(withDescription: "Location permission") { alert in
            for label in ["Allow While Using App", "Allow Once", "Don't Allow"] {
                if alert.buttons[label].exists {
                    alert.buttons[label].tap()
                    return true
                }
            }
            return false
        }

        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15),
                      "tab bar did not appear after launch")

        let tabs = ["Home", "Stories", "Places", "Survival", "Plan"]
        for label in tabs {
            XCTAssertTrue(app.tabBars.buttons[label].exists, "missing tab: \(label)")
        }

        attachScreenshot("tab-home")

        for label in ["Stories", "Places", "Survival", "Plan"] {
            app.tabBars.buttons[label].tap()
            // Let the tab settle; content loads from the bundled offline package.
            _ = app.tabBars.buttons[label].waitForExistence(timeout: 3)
            attachScreenshot("tab-\(label.lowercased())")
        }

        // The bundle ships 101 stories and 40 places. An empty list means the
        // content package failed to decode or the view never observed its model,
        // so fail loudly instead of shipping a blank app.
        app.tabBars.buttons["Stories"].tap()
        XCTAssertTrue(app.buttons["articleCard"].firstMatch.waitForExistence(timeout: 15),
                      "Stories tab rendered no bundled articles")
        attachScreenshot("stories-content")

        app.tabBars.buttons["Places"].tap()
        XCTAssertTrue(app.buttons["placeCard"].firstMatch.waitForExistence(timeout: 15),
                      "Places tab rendered no bundled places")
        attachScreenshot("places-content")

        app.tabBars.buttons["Home"].tap()
        let settingsButton = app.navigationBars.buttons["Settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 5), "missing Settings toolbar button")
        settingsButton.tap()
        attachScreenshot("settings")
        XCTAssertTrue(app.navigationBars.staticTexts["Settings"].waitForExistence(timeout: 5),
                      "Settings screen did not render")

        app.tabBars.buttons["Home"].tap()
        XCTAssertEqual(app.state, .runningForeground, "app left the foreground during tab walkthrough")
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
