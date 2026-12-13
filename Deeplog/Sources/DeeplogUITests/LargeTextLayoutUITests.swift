import XCTest

/// 大字号布局走查（Dynamic Type = accessibility3）。
///
/// 为什么单独一条：字号放大到 AX 档时最容易出的不是"字丑"，而是
/// **环里的数字溢出、控制按钮被顶出屏幕**——这两种都只有跑起来才看得见。
/// 本机没有真机也没有 Xcode，所以这条在 CI 模拟器上跑，截图进 artifact 供人工过目，
/// 同时用 frame 断言把"按钮还在屏幕内"变成机器可判定的条件。
///
/// 内容尺寸由 App 自己响应 `-uiTestDynamicType`（见 `DynamicTypeOverride`），
/// 不依赖 `-UIPreferredContentSizeCategoryName` 这类未文档化启动参数——
/// 那个参数在不同系统版本上时灵时不灵，截图绿了也不可信。
final class LargeTextLayoutUITests: XCTestCase {
    private var shotsDir: URL {
        let base = ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"] ?? "/tmp/deeplog-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    @discardableResult
    private func snap(_ name: String) -> Data {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: shotsDir.appendingPathComponent("\(name).png"))
        return png
    }

    private func waitAnchor(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        element.waitForExistence(timeout: timeout) && element.isHittable
    }

    func testAccessibilityLargeTextKeepsControlsOnScreen() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed", "-uiTestSkipOnboarding"]
        app.launchArguments += ["-uiTestDynamicType", "accessibility3"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]

        app.launch()

        guard waitAnchor(app.buttons["Start"], timeout: 15) else {
            XCTFail("大字号下 Home 的 Start 没出现——App 可能根本没起来")
            return
        }
        snap("12-large-text-home")

        // 先拍 Insights：此时还没有运行中的会话，tab 栏可达。
        // 放在 Start 之后就得处理「全屏计时页盖住 tab 栏」的问题，没必要。
        let insightsTab = app.tabBars.buttons["Insights"]
        if waitAnchor(insightsTab, timeout: 8) {
            insightsTab.tap()
            if app.navigationBars["Insights"].waitForExistence(timeout: 10) {
                sleep(1)
                snap("13-large-text-insights")
            }
            app.tabBars.buttons["Home"].tap()
            guard waitAnchor(app.buttons["Start"], timeout: 10) else {
                XCTFail("切回 Home 后 Start 未出现")
                return
            }
        }

        app.buttons["Start"].tap()

        let deepEntry = app.buttons["deepmode-entry"]
        if !waitAnchor(deepEntry, timeout: 5), app.buttons["Start"].isHittable {
            app.buttons["Start"].tap()
        }
        guard waitAnchor(deepEntry, timeout: 10) else {
            XCTFail("大字号下进不了计时页（deepmode-entry 未出现）")
            return
        }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.exists, "窗口应存在")
        XCTAssertLessThanOrEqual(
            deepEntry.frame.maxY,
            window.frame.maxY,
            "大字号把 Deep Mode 入口顶出了屏幕底部（环放大失控）"
        )
        XCTAssertGreaterThanOrEqual(
            deepEntry.frame.minY,
            window.frame.minY,
            "大字号把控制区顶出了屏幕顶部"
        )

        // 大字号下不该自动弹键盘：AX 档键盘吃掉半屏，一进计时页先把界面盖了，
        // 环和控制区全被压扁。等 2 秒再断言——键盘是异步上来的，
        // 立刻查会是假阴性（旧行为下也查不到）。截图放在断言之后，拍到的才是稳定态。
        sleep(2)
        XCTAssertFalse(
            app.keyboards.element.exists,
            "大字号下仍自动聚焦了输入框：键盘盖住了环与控制区"
        )
        snap("14-large-text-timer")

        // 收尾：把这条测试开出来的会话丢掉，避免污染同一模拟器上的后续走查
        let endButton = app.buttons["End session"]
        if waitAnchor(endButton, timeout: 5) {
            endButton.tap()
            let discard = app.buttons["Discard"]
            if waitAnchor(discard, timeout: 5) {
                discard.tap()
                let confirm = app.buttons["Discard session"]
                if waitAnchor(confirm, timeout: 5) {
                    confirm.tap()
                }
            }
        }
    }
}
