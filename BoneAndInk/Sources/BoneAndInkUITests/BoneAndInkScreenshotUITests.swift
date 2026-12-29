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

    /// 走查诊断必须进 artifact：CI 那步把 xcodebuild 输出 `tail -60`，NSLog 早被截掉，
    /// 上一轮只有 3 张图和一条 not-hittable，看不出点错了什么。
    private func log(_ line: String) {
        NSLog("BN-WALK \(line)")
        let url = shotsDir.appendingPathComponent("walk.log")
        guard let data = "BN-WALK \(line)\n".data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            try? handle.seekToEnd()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    /// 详情页的 Share Card、设置页的解锁横幅都在首屏之下：元素存在于可访问性树里但
    /// isHittable 为 false。先向上轻扫直到进入视口，再按元素自身 frame 点击。
    /// 最多 8 次，避免目标确实不存在时把页面一路扫到底。
    @discardableResult
    private func scrollToHittable(_ element: XCUIElement, _ label: String, maxSwipes: Int = 8) -> Bool {
        guard wait(element, timeout: 8) else {
            log("\(label): element missing")
            return false
        }
        var swipes = 0
        while !element.isHittable && swipes < maxSwipes {
            app.swipeUp()
            sleep(1)
            swipes += 1
        }
        log("\(label): frame=\(element.frame) hittable=\(element.isHittable) swipes=\(swipes)")
        return element.isHittable
    }

    /// tap() 会先 scroll-to-visible，落点却可能按滚动前的帧算：实测首页 hero 被点成了下面
    /// 那张 "Find your character" 卡，sheet 一压上来后面每一屏都塌。改用元素自身 frame 的
    /// 归一化坐标点击绕开那次滚动，并记下 frame 与落点屏，落错就留实拍 + 可访问性树。
    @discardableResult
    private func tap(_ element: XCUIElement, _ label: String, landing: XCUIElement? = nil) -> Bool {
        guard scrollToHittable(element, label) else {
            log("\(label): not hittable — \(app.debugDescription.prefix(3000))")
            return false
        }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(1)
        guard let landing else { return true }
        guard wait(landing, timeout: 6) else {
            log("\(label): wrong screen after tap — \(app.debugDescription.prefix(3000))")
            snap("99-stuck-after-\(label.replacingOccurrences(of: " ", with: "-"))")
            return false
        }
        return true
    }

    /// 误点进 finder sheet 时把走查拉回首页，否则后面每一屏都撞在同一个浮层上。
    private func recoverToHome() {
        let close = app.buttons["Close"].firstMatch
        guard close.exists else { return }
        log("recover: closing sheet")
        close.tap()
        sleep(1)
    }

    func testCaptureScreens() {
        app.launch()

        XCTAssertTrue(wait(app.tabBars.buttons["Explore"]), "Explore tab missing")
        sleep(1)
        snap("01-explore")

        // 首页主视觉是一整张卡，卡片本身即入口（HANDOFF §35），所以按 identifier 点，
        // 不再找早已被并进卡片的 "Evolution" 子标签。
        // 卡内那行小字是更准的落点：identifier 若被 SwiftUI 传到祖先容器，按钮 frame 的
        // 中心会落到卡片外面（上一轮就是这么点进了下面的 finder 卡），小字的中心必在卡内。
        let shareCard = app.buttons["Share Card"]
        let heroTag = app.staticTexts["GLYPH OF THE DAY"].firstMatch
        let heroCard = app.buttons["heroGlyph"]
        log("hero card frame=\(heroCard.frame) hero tag frame=\(heroTag.frame)")
        var onDetail = tap(heroTag, "hero tag", landing: shareCard)
        if !onDetail {
            recoverToHome()
            onDetail = tap(heroCard, "hero card", landing: shareCard)
        }
        if !onDetail { recoverToHome() }
        if onDetail {
            snap("02-glyph-detail")

            // Ink X-Ray：切到 Artwork 段再把透视滑杆推到 90%，拍一张墨层透视特写（1.3 亮点）。
            // 取不到不算失败：老布局或产品改动只影响这一张商店备选帧。
            let artworkSegment = app.buttons.matching(
                NSPredicate(format: "label == 'Artwork' OR label BEGINSWITH 'Artwork,'")).firstMatch
            if scrollToHittable(artworkSegment, "Artwork segment", maxSwipes: 3) {
                artworkSegment.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                sleep(1)
                let xraySlider = app.sliders["Ink X-Ray overlay"]
                if xraySlider.waitForExistence(timeout: 4) {
                    xraySlider.adjust(toNormalizedSliderPosition: 0.9)
                    sleep(1)
                    snap("02b-xray")
                    log("xray: captured 02b-xray")
                } else {
                    log("xray: slider missing")
                }
            }

            // 导出直达产物：详情页底部 Share Card 呼出当前字的导出工作台。
            if tap(shareCard, "Share Card", landing: app.navigationBars.buttons["Done"]) {
                snap("04-share")

                // 壁纸刚改成满屏比例（HANDOFF §39/§40），留一张实拍证据；取不到不算走查失败。
                // 样式选择器既不在 buttons 也不在 popUpButtons 的精确 name 下（两轮实测均 missing），
                // 按 label 跨元素类型找，命中哪个算哪个。
                let styleMenu = app.descendants(matching: .any).matching(
                    NSPredicate(format: "label CONTAINS 'Illustrated'")).firstMatch
                if tap(styleMenu, "style menu") {
                    // 纹身热转印标尺（1.3 亮点）：Stencil 样式带物理 cm/in 标尺。
                    let stencil = app.descendants(matching: .any).matching(
                        NSPredicate(format: "label == 'Stencil' OR label BEGINSWITH 'Stencil,'")).firstMatch
                    if tap(stencil, "Stencil") {
                        sleep(1)
                        snap("04b-stencil")
                        log("stencil: captured 04b-stencil")
                    }
                    let pureInk = app.descendants(matching: .any).matching(
                        NSPredicate(format: "label CONTAINS 'Pure Ink'")).firstMatch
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

            let paywallTitle = app.staticTexts.matching(
                NSPredicate(format: "label CONTAINS 'Bone & Ink Pro'")).firstMatch
            if tap(unlock, "Unlock all 80 characters", landing: paywallTitle) {
                sleep(1)
                snap("06-paywall")
            }
        }

        // continueAfterFailure = true 会让跳过的屏只在日志里留一行；收尾断言把漏掉的屏点名报出来。
        let expected = ["01-explore", "02-glyph-detail", "03-radicals", "04-share", "05-settings", "06-paywall"]
        let written = Set((try? FileManager.default.contentsOfDirectory(atPath: shotsDir.path)) ?? [])
        let missing = expected.filter { !written.contains("\($0).png") }
        log("done: written=\(written.sorted().filter { $0.hasSuffix(".png") }) missing=\(missing)")
        XCTAssertTrue(missing.isEmpty, "screenshot walk skipped: \(missing.joined(separator: ", "))")
    }
}
