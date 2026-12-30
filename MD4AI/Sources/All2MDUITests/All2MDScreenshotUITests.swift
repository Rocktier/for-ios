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

    func testCaptureStoreScreenshots() {
        app.launchArguments = [
            "-uiTestSkipOnboarding",
            "-uiTestSeed",
            "-md4ai.appearance", "light",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()

        let brand = app.staticTexts["home.brand"]
        guard waitElement(brand, "home.brand", timeout: 20) else { return }
        let recent = app.buttons["home.recent.0"]
        guard waitElement(recent, "home.recent.0") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("01-home")

        recent.tap()
        let readerAudit = app.buttons["reader.audit"]
        guard waitElement(readerAudit, "reader.audit") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("02-reader")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.8)
        snap("02b-reader-scrolled")

        readerAudit.tap()
        let headline = app.staticTexts["audit.headline"]
        guard waitElement(headline, "audit.headline") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("03-audit")

        let unlock = app.buttons["audit.unlock"]
        guard waitElement(unlock, "audit.unlock", timeout: 6) else { return }
        scrollUntilHittable(unlock)
        Thread.sleep(forTimeInterval: 0.6)
        snap("03b-audit-fix")

        unlock.tap()
        let paywallClose = app.buttons["paywall.close"]
        guard waitElement(paywallClose, "paywall.close") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("04-paywall")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.8)
        snap("04b-paywall-scrolled")

        let required = ["01-home.png", "02-reader.png", "03-audit.png", "04-paywall.png"]
        let missing = required.filter {
            !FileManager.default.fileExists(atPath: shotsDir.appendingPathComponent($0).path)
        }
        XCTAssertTrue(missing.isEmpty, "Missing screenshots: \(missing.joined(separator: ", "))")
    }
}
