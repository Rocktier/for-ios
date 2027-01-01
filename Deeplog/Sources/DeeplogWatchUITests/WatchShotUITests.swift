import XCTest

/// Apple Watch 的 App Store 截图走查（CI 配对模拟器实拍）。
///
/// 产物写入 `SCREENSHOTS_DIR`（CI 用 `TEST_RUNNER_SCREENSHOTS_DIR` 前缀转发），
/// 命名与 iPhone 侧走查同构：序号-屏名，交给 `compose-store-screenshots.swift` 加标注。
///
/// 走查规则：
/// 1. 数据靠 `-uiTestSeed` 播种（见 `WatchStore.seedForUITestsIfNeeded`），模拟器容器一次性，
///    不播种时表盘与项目页都是「No practice project yet」空态，商店图不能用；
/// 2. 计时页要单独一次启动并加 `-uiTestDeepActive`：Home 页一旦有活会话就渲染计时器，
///    同一次启动里拍不到表盘；
/// 3. 三页是 `.verticalPage` 的 TabView，实测上滑即下一页（run `53103841020` 的 01→02 帧为证），
///    所以只往上滑并允许补滑；失败时把当前可见标签打出来（不裸 sleep、不瞎点）。
final class WatchShotUITests: XCTestCase {
    private var app: XCUIApplication!

    private var shotsDir: URL {
        let base = ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"] ?? "/tmp/deeplog-watch-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        app = XCUIApplication()
    }

    private func launch(seed: Bool = true, extraArguments: [String] = []) {
        var arguments = extraArguments
        if seed { arguments.append("-uiTestSeed") }
        // 语言每次启动都要重给：新实例不继承上一个 app 的 launchArguments
        arguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments = arguments
        app.launch()
    }

    /// 抓一张图并把真实像素尺寸打进日志：模拟器换设备后尺寸会变，
    /// 标注脚本与 ASC 的 displayType 都按这一行核对（ASC 只收 416×496 给 APP_WATCH_SERIES_10）。
    @discardableResult
    private func snap(_ name: String) -> Bool {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let path = shotsDir.appendingPathComponent("\(name).png")
        try? png.write(to: path)
        print("SHOT \(name) bytes=\(png.count) px=\(Self.pngSize(png) ?? "unknown") sim=\(ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "unknown")")
        return FileManager.default.fileExists(atPath: path.path)
    }

    /// 产物落盘后的字节数，用来判断两张帧是不是同一张（缺文件返回 -1，不会误判成相等）。
    private static func bytes(_ name: String) -> Int {
        let base = ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"] ?? "/tmp/deeplog-watch-shots"
        let url = URL(fileURLWithPath: base).appendingPathComponent("\(name).png")
        return (try? Data(contentsOf: url).count) ?? -1
    }

    /// 从 PNG 的 IHDR 直接读宽高（不引 CoreGraphics，测试进程里最省事的自证）。
    private static func pngSize(_ data: Data) -> String? {
        guard data.count > 24, Array(data.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        else { return nil }
        func be32(_ offset: Int) -> Int {
            (Int(data[data.startIndex + offset]) << 24)
                | (Int(data[data.startIndex + offset + 1]) << 16)
                | (Int(data[data.startIndex + offset + 2]) << 8)
                | Int(data[data.startIndex + offset + 3])
        }
        return "\(be32(16))x\(be32(20))"
    }

    /// 翻页到 TabView 的下一页：只上滑，最多补三次。
    ///
    /// 不做下滑兜底：下滑会退回上一页，跑完再拍就得到首页的重影
    /// （run `53103841020` 的 `03-watch-projects` 与 `01-watch-dial-home` 字节数完全相同）。
    private func goToNextPage(anchoredBy anchor: XCUIElement, timeout: TimeInterval = 12) -> Bool {
        if anchor.waitForExistence(timeout: 2) { return true }
        for _ in 0..<3 {
            app.swipeUp()
            if anchor.waitForExistence(timeout: timeout / 3) { return true }
        }
        // watchOS 的查询谓词不认 isDisplayed（会抛 XCTElementQueryInvalidPredicate），只能直接列标签
        print("WATCH-NAV-FAIL anchor=\(anchor.description) visible=" +
              app.descendants(matching: .any).allElementsBoundByIndex
                  .map { $0.label }.filter { !$0.isEmpty }.prefix(40).joined(separator: " | "))
        return false
    }

    /// 按钮的可访问性标签是把 label 里所有文本拼起来的（"Language, 45 min"），精确名匹配不到。
    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// 关掉盖住整张图的系统弹窗（手表上常见的是通知权限）。
    private func dismissSystemAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: 1.5) else { return }
        let buttons = alert.buttons
        guard buttons.count > 0 else { return }
        buttons.element(boundBy: buttons.count - 1).tap()
    }

    func testDialHomeLedgerProjects() throws {
        launch()
        dismissSystemAlert()

        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 45),
                      "表盘页没出 Start：种子未生效或仍停在空态（Expected Piano 项目）")
        XCTAssertTrue(app.staticTexts["Piano"].waitForExistence(timeout: 5), "表盘没显示选中的 Piano 项目")
        XCTAssertTrue(snap("01-watch-dial-home"), "01-watch-dial-home 没落盘")

        XCTAssertTrue(goToNextPage(anchoredBy: app.staticTexts["This week"]),
                      "腕上台账页没出来：找不到 This week 锚点")
        XCTAssertTrue(snap("02-watch-ledger"), "02-watch-ledger 没落盘")

        XCTAssertTrue(goToNextPage(anchoredBy: button(containing: "Language")),
                      "项目页没出来：找不到 Language 条目")
        XCTAssertTrue(snap("03-watch-projects"), "03-watch-projects 没落盘")
        // 同字节 = 同一帧：翻页没生效，商店图会重复
        XCTAssertNotEqual(Self.bytes("03-watch-projects"), Self.bytes("01-watch-dial-home"),
                          "03 与 01 是同一帧，项目页没真正拍下来")
    }

    func testDeepModeChronometer() throws {
        launch(extraArguments: ["-uiTestDeepActive"])
        dismissSystemAlert()

        let deep = app.staticTexts["Deep Mode"]
        XCTAssertTrue(deep.waitForExistence(timeout: 45),
                      "Deep Mode 计时页没出来：-uiTestDeepActive 未生效或被同步快照覆盖")
        XCTAssertTrue(snap("04-watch-deep-mode"), "04-watch-deep-mode 没落盘")
    }
}
