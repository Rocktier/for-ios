import XCTest

/// CI screenshot walkthrough for Bone & Ink.
/// Writes 6.9" PNGs to TEST_RUNNER_SCREENSHOTS_DIR (fallback /tmp/boneandink-shots).
@MainActor
final class BoneAndInkScreenshotUITests: XCTestCase {
    private let app = XCUIApplication()

    private var shotsDir: URL {
        let env = ProcessInfo.processInfo.environment
        let base = env["TEST_RUNNER_SCREENSHOTS_DIR"]
            ?? env["SCREENSHOTS_DIR"]
            ?? "/tmp/boneandink-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: shotsDir.appendingPathComponent("\(name).png"))
    }

    private func wait(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        element.waitForExistence(timeout: timeout)
    }

    func testCaptureScreens() {
        app.launch()

        XCTAssertTrue(wait(app.tabBars.buttons["Explore"]), "Explore tab missing")
        sleep(1)
        snap("01-explore")

        if wait(app.buttons["Evolution"], timeout: 5) {
            app.buttons["Evolution"].firstMatch.tap()
            sleep(1)
            snap("02-glyph-detail")
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
        }

        if wait(app.tabBars.buttons["Radicals"], timeout: 5) {
            app.tabBars.buttons["Radicals"].tap()
            sleep(1)
            snap("03-radicals")
        }

        if wait(app.tabBars.buttons["Share"], timeout: 5) {
            app.tabBars.buttons["Share"].tap()
            sleep(1)
            snap("04-share")
        }

        if wait(app.tabBars.buttons["Settings"], timeout: 5) {
            app.tabBars.buttons["Settings"].tap()
            sleep(1)
            snap("05-settings")

            let unlock = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Unlock all 80 characters'")).firstMatch
            if wait(unlock, timeout: 6) {
                unlock.tap()
                let paywallTitle = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'Bone & Ink Pro'")).firstMatch
                if wait(paywallTitle, timeout: 8) {
                    sleep(1)
                    snap("06-paywall")
                }
            }
        }
    }
}
