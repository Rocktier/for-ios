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

        // 首页主视觉是一整张卡，卡片本身即入口（HANDOFF §35），所以按 identifier 点，
        // 不再找早已被并进卡片的 "Evolution" 子标签。
        let hero = app.buttons["heroGlyph"]
        if wait(hero, timeout: 8) {
            hero.tap()
            sleep(1)
            snap("02-glyph-detail")

            // 导出直达产物：详情页底部 Share Card 呼出当前字的导出工作台。
            if wait(app.buttons["Share Card"], timeout: 5) {
                app.buttons["Share Card"].firstMatch.tap()
                sleep(1)
                snap("04-share")

                // 壁纸刚改成满屏比例（HANDOFF §39），留一张实拍证据；取不到不算走查失败。
                let byLabel = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Style'")).firstMatch
                let styleMenu = byLabel.exists ? byLabel : app.buttons["Illustrated"].firstMatch
                if wait(styleMenu, timeout: 4) {
                    styleMenu.tap()
                    let pureInk = app.buttons["Pure Ink"].firstMatch
                    if wait(pureInk, timeout: 4) {
                        pureInk.tap()
                        sleep(1)
                        snap("07-wallpaper")
                    }
                }

                let done = app.navigationBars.buttons["Done"]
                if done.exists { done.tap() }
            }

            // 详情页导航栏分享键与底部按钮同源，无需再点。
            app.tabBars.buttons["Explore"].tap()
            sleep(1)
        }

        if wait(app.tabBars.buttons["Radicals"], timeout: 5) {
            app.tabBars.buttons["Radicals"].tap()
            sleep(1)
            snap("03-radicals")
        }

        // Settings 已从导航栏挪进 Explore 顶部的品牌行（HANDOFF §35），齿轮靠 identifier 找。
        app.tabBars.buttons["Explore"].tap()
        let gear = app.buttons["settingsGear"]
        if wait(gear, timeout: 8) {
            gear.tap()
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

        // continueAfterFailure = true 会让缺图只在日志里留一行；收尾断言把漏掉的屏点名报出来，
        // 免得产物静默变成两张还以为整条走查跑通了。
        let expected = ["01-explore", "02-glyph-detail", "03-radicals", "04-share", "05-settings", "06-paywall"]
        let written = Set((try? FileManager.default.contentsOfDirectory(atPath: shotsDir.path)) ?? [])
        let missing = expected.filter { !written.contains("\($0).png") }
        XCTAssertTrue(missing.isEmpty, "screenshot walk skipped: \(missing.joined(separator: ", "))")
    }
}
