import XCTest

/// CI App Store screenshot walkthrough. Navigation uses accessibility identifiers.
/// Screenshots are written to TEST_RUNNER_SCREENSHOTS_DIR (set by md4ai-ci.yml),
/// falling back to /tmp/md4ai-shots.
@MainActor
final class All2MDScreenshotUITests: XCTestCase {
    private let app = XCUIApplication()

    private var shotsDir: URL {
        let env = ProcessInfo.processInfo.environment
        let base = env["TEST_RUNNER_SCREENSHOTS_DIR"]
            ?? env["SCREENSHOTS_DIR"]
            ?? "/tmp/md4ai-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["TEST_RUNNER_SCREENSHOTS_DIR"] != nil || env["SCREENSHOTS_DIR"] != nil else {
            throw XCTSkip("Set TEST_RUNNER_SCREENSHOTS_DIR to capture App Store screenshots.")
        }
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let url = shotsDir.appendingPathComponent("\(name).png")
        do {
            try png.write(to: url)
        } catch {
            XCTFail("Could not write \(name).png: \(error)")
        }
    }

    private func waitElement(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 12) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            print("=== MISSING \(label) · hierarchy ===")
            print(app.debugDescription)
            XCTFail("\(label) never appeared")
            return false
        }
        return true
    }

    private func scrollUntilHittable(_ element: XCUIElement, maxSwipes: Int = 4) {
        for _ in 0..<maxSwipes where !(element.exists && element.isHittable) {
            app.swipeUp()
            _ = element.waitForExistence(timeout: 1)
        }
    }

    private func baseArguments(unlockPro: Bool) -> [String] {
        var args = [
            "-uiTestSkipOnboarding",
            "-uiTestSeed",
            "-md4ai.appearance", "light",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        if unlockPro { args.append("-uiTestUnlockPro") }
        return args
    }

    func testCaptureStoreScreenshots() {
        // Phase A — Pro redaction hero shots on the built-in demo contract.
        app.launchArguments = baseArguments(unlockPro: true)
        app.launch()

        let brand = app.staticTexts["home.brand"]
        guard waitElement(brand, "home.brand", timeout: 20) else { return }
        let demo = app.buttons["home.demoContract"]
        guard waitElement(demo, "home.demoContract") else { return }
        scrollUntilHittable(demo)
        demo.tap()

        let readerAudit = app.buttons["reader.audit"]
        guard waitElement(readerAudit, "reader.audit") else { return }
        let redact = app.buttons["reader.redact"]
        guard waitElement(redact, "reader.redact") else { return }
        redact.tap()
        Thread.sleep(forTimeInterval: 2.6)
        snap("01-redact")

        let unmask = app.buttons["reader.unmask"]
        guard waitElement(unmask, "reader.unmask", timeout: 6) else { return }
        unmask.tap()
        let sample = app.buttons["unmask.sample"]
        guard waitElement(sample, "unmask.sample", timeout: 8) else { return }
        sample.tap()
        let preview = app.staticTexts["unmask.preview"]
        guard waitElement(preview, "unmask.preview", timeout: 8) else { return }
        Thread.sleep(forTimeInterval: 0.8)
        snap("02-unmask")
        let unmaskClose = app.buttons["unmask.close"]
        guard waitElement(unmaskClose, "unmask.close", timeout: 6) else { return }
        unmaskClose.tap()

        let shield = app.buttons["reader.shield"]
        guard waitElement(shield, "reader.shield", timeout: 6) else { return }
        shield.tap()
        let inspectorClose = app.buttons["redact.close"]
        guard waitElement(inspectorClose, "redact.close", timeout: 8) else { return }
        Thread.sleep(forTimeInterval: 1.0)
        snap("03-shield")
        inspectorClose.tap()

        // Phase B — Free tier: demo redact hits the contextual paywall.
        app.terminate()
        app.launchArguments = baseArguments(unlockPro: false)
        app.launch()

        guard waitElement(brand, "home.brand", timeout: 20) else { return }
        guard waitElement(demo, "home.demoContract") else { return }
        scrollUntilHittable(demo)
        demo.tap()
        guard waitElement(readerAudit, "reader.audit") else { return }
        guard waitElement(redact, "reader.redact") else { return }
        redact.tap()
        let paywallClose = app.buttons["paywall.close"]
        guard waitElement(paywallClose, "paywall.close") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("04-paywall")
        paywallClose.tap()

        // Phase C — Free audit shot from the sample report.
        app.terminate()
        app.launchArguments = baseArguments(unlockPro: false)
        app.launch()

        guard waitElement(brand, "home.brand", timeout: 20) else { return }
        let sampleCard = app.buttons["home.sample"]
        guard waitElement(sampleCard, "home.sample") else { return }
        scrollUntilHittable(sampleCard)
        sampleCard.tap()
        guard waitElement(readerAudit, "reader.audit") else { return }
        readerAudit.tap()
        let headline = app.staticTexts["audit.headline"]
        guard waitElement(headline, "audit.headline") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("05-audit")

        let required = ["01-redact.png", "02-unmask.png", "03-shield.png", "04-paywall.png", "05-audit.png"]
        let missing = required.filter {
            !FileManager.default.fileExists(atPath: shotsDir.appendingPathComponent($0).path)
        }
        XCTAssertTrue(missing.isEmpty, "Missing screenshots: \(missing.joined(separator: ", "))")
    }
}
