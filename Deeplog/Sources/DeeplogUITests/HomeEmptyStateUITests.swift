import XCTest

/// 空态那两张场景卡（Home / Insights 的 `dl-scene-empty`）只在库里没有项目时渲染。
///
/// 它必须独占一次启动：SwiftData 库在同一个模拟器容器里跨启动持久，
/// `-uiTestSeed` 的含义是「这次不播种」而不是「把库清空」——同一次走查里
/// 前面已经播过 Piano，重启后 Home 照样有内容（run 50579873620 的
/// `99-stuck-home-empty.png` 实锤：拍到的仍是 25.3 h 的 Piano 表盘）。
/// CI 在跑这个类之前先 `simctl uninstall`，容器才是真干净的。
final class HomeEmptyStateUITests: XCTestCase {
    private var shotsDir: URL {
        let base = ProcessInfo.processInfo.environment["SCREENSHOTS_DIR"] ?? "/tmp/deeplog-shots"
        return URL(fileURLWithPath: base)
    }

    func testCaptureEmptyStates() throws {
        try FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTestSkipOnboarding", "-uiTestTrialExpired",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        app.launch()
        dismissPendingSystemAlert(in: app)

        let cta = app.buttons["Create your first project"]
        XCTAssertTrue(
            cta.waitForExistence(timeout: 15),
            "干净容器下 Home 没出空态：Create your first project 不在屏上")
        XCTAssertTrue(cta.isHittable, "空态 CTA 在元素树里却点不到（被场景卡挤出可点区）")
        XCTAssertTrue(app.staticTexts["See your practice compound."].exists,
            "空态标题缺失：CTA 来自别的界面")
        snap("17-home-empty")

        let insights = app.tabBars.buttons["Insights"]
        XCTAssertTrue(insights.waitForExistence(timeout: 8), "底部 Tab 应有 Insights")
        insights.tap()
        XCTAssertTrue(
            app.staticTexts["Nothing recorded yet"].waitForExistence(timeout: 10),
            "无会话时 Insights 没出空态")
        snap("18-insights-empty")
        app.terminate()
    }

    /// 场景卡本身是装饰图（`accessibilityHidden`），元素树读不到，只能靠图落盘自证：
    /// 文件名断言保证这两张进得了 artifact，肉眼确认卡片真的渲染出来。
    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let url = shotsDir.appendingPathComponent("\(name).png")
        try? png.write(to: url)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "\(name).png 没落盘")
    }

    /// TCC 弹窗有时挂在被测 App、有时挂在 SpringBoard，两边都查；点最后一个按钮。
    private func dismissPendingSystemAlert(in app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for candidate in [app, springboard] {
            let alert = candidate.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1.5) else { continue }
            let buttons = alert.buttons
            guard buttons.count > 0 else { continue }
            buttons.element(boundBy: buttons.count - 1).tap()
            return
        }
    }
}
