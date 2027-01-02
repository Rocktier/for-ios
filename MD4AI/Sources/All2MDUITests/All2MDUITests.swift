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

    func testDemoContractRedactionPaywallGate() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestSkipOnboarding"]
        app.launch()

        let brand = app.staticTexts["home.brand"]
        XCTAssertTrue(brand.waitForExistence(timeout: 20), "home should show brand")

        let demo = app.buttons["home.demoContract"]
        XCTAssertTrue(demo.waitForExistence(timeout: 8), "home offers the demo contract")
        if !demo.isHittable { app.swipeUp() }
        demo.tap()

        let readerAudit = app.buttons["reader.audit"]
        XCTAssertTrue(readerAudit.waitForExistence(timeout: 12), "demo contract opens reader")

        let redact = app.buttons["reader.redact"]
        XCTAssertTrue(redact.waitForExistence(timeout: 6), "redact lives in the reader bottom toolbar")
        redact.tap()
        let paywallClose = app.buttons["paywall.close"]
        XCTAssertTrue(paywallClose.waitForExistence(timeout: 8), "free redaction opens the paywall")
        paywallClose.tap()

        let unmask = app.buttons["reader.unmask"]
        XCTAssertTrue(unmask.waitForExistence(timeout: 6), "unmask lives in the reader bottom toolbar")
        unmask.tap()
        XCTAssertTrue(paywallClose.waitForExistence(timeout: 8), "free unmask opens the paywall")
        paywallClose.tap()

        let shield = app.buttons["reader.shield"]
        XCTAssertTrue(shield.waitForExistence(timeout: 6), "shield lives in the reader bottom toolbar")
        shield.tap()
        XCTAssertTrue(paywallClose.waitForExistence(timeout: 8), "free inspector opens the paywall")
        paywallClose.tap()
    }

    func testOnboardingFinishedOpensDemoContract() {
        let app = XCUIApplication()
        app.launchArguments = ["-md4ai.onboarding.done", "NO"]
        app.launch()

        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 20), "first launch shows the walkthrough")
        let next = app.buttons["onboarding.next"]
        if next.waitForExistence(timeout: 4) {
            next.tap()
            next.tap()
        }
        let done = app.buttons["onboarding.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 6), "last card offers the final action")
        done.tap()

        XCTAssertTrue(app.buttons["reader.audit"].waitForExistence(timeout: 12), "finishing onboarding opens the demo contract")
        let redact = app.buttons["reader.redact"]
        XCTAssertTrue(redact.waitForExistence(timeout: 6), "demo contract shows the promoted redact action")
        redact.tap()
        XCTAssertTrue(app.buttons["paywall.close"].waitForExistence(timeout: 8), "first redaction taps into the paywall")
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
