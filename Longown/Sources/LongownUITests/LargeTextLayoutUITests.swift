import XCTest

/// Dynamic Type walkthrough. The override is injected via -uiTestDynamicType;
/// production always follows the user's system setting.
@MainActor
final class LargeTextLayoutUITests: XCTestCase {
    private let app = XCUIApplication()

    private var shotsDir: URL {
        let env = ProcessInfo.processInfo.environment
        let base = env["TEST_RUNNER_SCREENSHOTS_DIR"] ?? "/tmp/longown-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: shotsDir.appendingPathComponent("large-\(name).png"))
    }

    private func tab(_ id: String, index: Int) -> XCUIElement {
        let byID = app.buttons[id]
        if byID.exists { return byID }
        return app.tabBars.buttons.element(boundBy: index)
    }

    func testLargeTextLayout() {
        app.launchArguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding", "-uiTestDynamicType", "accessibility3",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()

        guard tab("tab.items", index: 0).waitForExistence(timeout: 15) else {
            XCTFail("Items tab missing under large text")
            return
        }
        Thread.sleep(forTimeInterval: 1)
        snap("01-items")

        if let row = app.buttons.allElementsBoundByIndex.first(where: { $0.identifier.hasPrefix("item.row.") }),
           row.waitForExistence(timeout: 8), row.isHittable {
            row.tap()
            if app.buttons["detail.share"].waitForExistence(timeout: 8) {
                Thread.sleep(forTimeInterval: 0.5)
                snap("02-detail")
            }
        }
    }
}
