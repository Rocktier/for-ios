import XCTest

@MainActor
final class All2MDUITests: XCTestCase {
    func testSampleReportFlowAndPaywallGate() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestSkipOnboarding"]
        app.launch()

        let brand = app.staticTexts["home.brand"]
        XCTAssertTrue(brand.waitForExistence(timeout: 20), "home should show brand")

        app.buttons["home.settings"].tap()
        let closeSettings = app.buttons["settings.close"]
        XCTAssertTrue(closeSettings.waitForExistence(timeout: 8), "settings sheet opens")
        let dark = app.buttons["settings.appearance.dark"]
        if dark.waitForExistence(timeout: 3) {
            dark.tap()
        }
        closeSettings.tap()
        XCTAssertTrue(brand.waitForExistence(timeout: 8), "settings closes back to home")

        app.buttons["home.sample"].tap()
        let readerAudit = app.buttons["reader.audit"]
        XCTAssertTrue(readerAudit.waitForExistence(timeout: 12), "sample report opens reader")

        app.buttons["reader.mode.markdown"].tap()
        XCTAssertTrue(app.staticTexts["markdown.source"].waitForExistence(timeout: 6), "markdown source mode shows source")
        app.buttons["reader.mode.rendered"].tap()

        app.buttons["reader.copy"].tap()
        XCTAssertTrue(app.staticTexts["toast"].waitForExistence(timeout: 5), "copy shows toast")

        app.buttons["reader.outline"].tap()
        let outlineClose = app.buttons["outline.close"]
        XCTAssertTrue(outlineClose.waitForExistence(timeout: 6), "outline sheet opens")
        outlineClose.tap()

        readerAudit.tap()
        XCTAssertTrue(app.staticTexts["audit.headline"].waitForExistence(timeout: 8), "audit report opens")

        let unlock = app.buttons["audit.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 6), "free audit shows unlock gate")
        unlock.tap()
        let paywallClose = app.buttons["paywall.close"]
        XCTAssertTrue(paywallClose.waitForExistence(timeout: 8), "paywall opens from audit gate")
        paywallClose.tap()
    }

    func testOnboardingSkipReachesWorkbench() {
        let app = XCUIApplication()
        app.launchArguments = ["-md4ai.onboarding.done", "NO"]
        app.launch()

        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 20), "first launch shows the walkthrough")
        let next = app.buttons["onboarding.next"]
        if next.exists {
            next.tap()
            next.tap()
        }
        XCTAssertTrue(app.buttons["onboarding.done"].waitForExistence(timeout: 6), "last card offers the final action")
        skip.tap()
        XCTAssertTrue(app.staticTexts["home.brand"].waitForExistence(timeout: 10), "skip lands on the workbench")
    }
}
