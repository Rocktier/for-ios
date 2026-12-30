import XCTest

/// Verifies the buy button is reachable and produces observable feedback.
/// This does NOT prove a purchase happened — sandbox purchase needs a real device.
@MainActor
final class PaywallTapUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTapBuyButtonProducesFeedback() throws {
        app.launchArguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()

        // 付费墙挂在 Settings tab 内，走真实入口：Settings → Pro。
        let settings = app.buttons["tab.settings"]
        if settings.waitForExistence(timeout: 15) {
            settings.tap()
        } else {
            app.tabBars.buttons.element(boundBy: 2).tap()
        }
        let pro = app.buttons["settings.pro"]
        guard pro.waitForExistence(timeout: 10) else {
            print(app.debugDescription)
            XCTFail("Pro entry missing in settings")
            return
        }
        pro.tap()

        let buy = app.buttons["paywall.buy"]
        let appeared = buy.waitForExistence(timeout: 20)
        if !appeared { print(app.debugDescription) }
        XCTAssertTrue(appeared, "Paywall never appeared")
        XCTAssertTrue(buy.isHittable, "Buy button not hittable")

        buy.tap()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deadline = Date().addingTimeInterval(15)
        var feedback = false
        while Date() < deadline {
            if app.alerts.firstMatch.exists { feedback = true; break }
            if springboard.alerts.firstMatch.exists { feedback = true; break }
            for label in ["Buy", "Purchase", "Confirm", "Double Click"] where app.buttons[label].exists {
                feedback = true
                break
            }
            if feedback { break }
            Thread.sleep(forTimeInterval: 0.5)
        }

        XCTAssertEqual(app.state, .runningForeground, "App crashed after tapping buy")
        XCTAssertTrue(feedback, "No observable feedback within 15s of tapping buy")
    }
}
