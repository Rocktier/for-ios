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

    /// tap() 会先 scroll-to-visible，落点却可能按滚动前的帧算：实测首页 hero 被点成了下面
    /// 那张 "Find your character" 卡，sheet 一压上来后面每一屏都塌。改用元素自身 frame 的
    /// 归一化坐标点击，跳过那次滚动；点完再确认到了该到的屏，落错就把可访问性树打进日志。
    @discardableResult
    private func tap(_ element: XCUIElement, _ label: String, landing: XCUIElement? = nil) -> Bool {
        guard wait(element, timeout: 8) else {
            NSLog("BN-WALK \(label): element missing")
            return false
        }
        guard element.isHittable else {
            NSLog("BN-WALK \(label): element not hittable\n\(app.debugDescription)")
            return false
        }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(1)
        guard let landing else { return true }
        guard wait(landing, timeout: 6) else {
            NSLog("BN-WALK \(label): wrong screen after tap\n\(app.debugDescription)")
            return false
        }
        return true
    }

    func testCaptureScreens() {
        app.launch()

        XCTAssertTrue(wait(app.tabBars.buttons["Explore"]), "Explore tab missing")
        sleep(1)
        snap("01-explore")

        // 首页主视觉是一整张卡，卡片本身即入口（HANDOFF §35），所以按 identifier 点，
        // 不再找早已被并进卡片的 "Evolution" 子标签。
        let shareCard = app.buttons["Share Card"]
        if tap(app.buttons["heroGlyph"], "hero", landing: shareCard) {
            snap("02-glyph-detail")

            // 导出直达产物：详情页底部 Share Card 呼出当前字的导出工作台。
            if tap(shareCard, "Share Card", landing: app.navigationBars.buttons["Done"]) {
                snap("04-share")

                // 壁纸刚改成满屏比例（HANDOFF §39/§40），留一张实拍证据；取不到不算走查失败。
                let styleMenu = app.buttons["Illustrated"].firstMatch
                if tap(styleMenu, "style menu") {
                    let pureInk = app.buttons["Pure Ink"].firstMatch
                    if tap(pureInk, "Pure Ink") {
                        sleep(1)
                        snap("07-wallpaper")
                    }
                }

                tap(app.navigationBars.buttons["Done"], "Done")
            }

            // 详情页导航栏分享键与底部按钮同源，无需再点。
            tap(app.tabBars.buttons["Explore"], "Explore tab")
        }

        let radicalsSubtitle = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'families they build'")).firstMatch
        if tap(app.tabBars.buttons["Radicals"], "Radicals tab", landing: radicalsSubtitle) {
            snap("03-radicals")
        }

        // Settings 已从导航栏挪进 Explore 顶部的品牌行（HANDOFF §35），齿轮靠 identifier 找。
        let unlock = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Unlock all 80 characters'")).firstMatch
        if tap(app.tabBars.buttons["Explore"], "Explore tab again"),
            tap(app.buttons["settingsGear"], "settingsGear", landing: unlock) {
            snap("05-settings")

            if tap(unlock, "Unlock all 80 characters",
                   landing: app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Bone & Ink Pro'")).firstMatch) {
                sleep(1)
                snap("06-paywall")
            }
        }

        // continueAfterFailure = true 会让跳过的屏只在日志里留一行；收尾断言把漏掉的屏点名报出来。
        let expected = ["01-explore", "02-glyph-detail", "03-radicals", "04-share", "05-settings", "06-paywall"]
        let written = Set((try? FileManager.default.contentsOfDirectory(atPath: shotsDir.path)) ?? [])
        let missing = expected.filter { !written.contains("\($0).png") }
        XCTAssertTrue(missing.isEmpty, "screenshot walk skipped: \(missing.joined(separator: ", "))")
    }
}
