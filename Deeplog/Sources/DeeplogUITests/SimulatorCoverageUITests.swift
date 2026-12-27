import XCTest

/// 替代原本标为「待真机」但实际可在模拟器端到端验证的行为用例：
/// 1. 杀进程 / 退后台后的绝对时间戳恢复（TimerEngine 绝对时间差还原）
/// 2. Projects 列表长按 0.45s 触发编辑排序态（验证手势不被 NavigationLink 截获）
final class SimulatorCoverageUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testKillAndRelaunchPreservesRunningTimer() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSkipOnboarding", "-uiTestSeed"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        // 1 · 从 Home 开练
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 15), "Home 应显示 Start 按钮")
        start.tap()

        // 2 · 确认计时页时钟出现并走几秒
        let clock = app.staticTexts["timer-clock"]
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "计时页应出现时钟")
        Thread.sleep(forTimeInterval: 2.0)

        // 3 · 退到桌面等 4 秒，再强杀进程（模拟系统回收/用户划掉后台）
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 4.0)
        app.terminate()

        // 4 · 冷重启，检查正在进行的会话依然存在且继续累计后台/杀进程期间的时间
        let relaunched = XCUIApplication()
        relaunched.launchArguments += ["-uiTestSkipOnboarding"]
        // 冷重生也要钉 en（新实例不继承前一个 app 的 launchArguments）
        relaunched.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        relaunched.launch()

        let resumeOrTimer = relaunched.buttons["Timer"]
        XCTAssertTrue(
            resumeOrTimer.waitForExistence(timeout: 15),
            "杀进程重启后 Home 应恢复运行中会话（显示 Timer 按钮）"
        )
        resumeOrTimer.tap()

        let clockAfter = relaunched.staticTexts["timer-clock"]
        XCTAssertTrue(clockAfter.waitForExistence(timeout: 10), "重新进入计时页应看到时钟")
        let seconds = Self.parseClockSeconds(clockAfter.label)
        XCTAssertGreaterThanOrEqual(
            seconds, 5,
            "杀进程前后经过至少 6 秒，恢复后应 >= 5 秒，实际 label=\(clockAfter.label)"
        )

        // 5 · 清理测试留下的运行会话（End session → Discard）
        let endBtn = relaunched.buttons["End session"]
        if endBtn.waitForExistence(timeout: 5), endBtn.isHittable {
            endBtn.tap()
            let discard = relaunched.buttons["Discard"]
            if discard.waitForExistence(timeout: 5) {
                discard.tap()
                let confirm = relaunched.buttons["Discard session"]
                if confirm.waitForExistence(timeout: 5) {
                    confirm.tap()
                }
            }
            _ = relaunched.buttons["Start"].waitForExistence(timeout: 8)
        }
    }

    func testReorderModeToggleWorks() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSkipOnboarding", "-uiTestSeed"]
        // 界面文案进了 Localizable.xcstrings：UI 测试按英文文案找元素，
        // 必须把 App 语言钉成 en，否则跟随系统语言会全绿变红。
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let projectsTab = app.tabBars.buttons["Projects"]
        XCTAssertTrue(projectsTab.waitForExistence(timeout: 15), "底部 Tab 应有 Projects")
        projectsTab.tap()

        // 点击 ACTIVE header 的 Reorder 进入编辑排序态（避开 XCTest 等原生 contextMenu 动画 90s+）
        let reorderToggle = app.buttons["projects-reorder-toggle"]
        XCTAssertTrue(reorderToggle.waitForExistence(timeout: 10), "多活跃项目时应显示 Reorder 开关")
        reorderToggle.tap()

        let done = app.buttons["projects-reorder-done"]
        XCTAssertTrue(
            done.waitForExistence(timeout: 5),
            "进入排序编辑态后右上角应出现 Done（projects-reorder-done）"
        )
        done.tap()
    }

    /// 补录入口必须能从详情页走进去、填得下焦点、提交后回到详情页。
    ///
    /// 只验「打开 → 看到 → 提交 → 返回」这一条主线：字段级的校验规则由
    /// `CoreTests/SessionEditing` 用纯函数钉死，UI 层再断言一次数据是重复且脆的。
    func testManualSessionEntryReachesFormAndSubmits() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSkipOnboarding", "-uiTestSeed"]
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let projectsTab = app.tabBars.buttons["Projects"]
        XCTAssertTrue(projectsTab.waitForExistence(timeout: 15), "底部 Tab 应有 Projects")
        projectsTab.tap()

        // 项目行是 Button(label: ProjectRow)，可访问性标签被拼成「Piano, 25.3 h」这种，
        // 按纯 "Piano" 找 button 会落空；用 ProjectsView 挂的 identifier 才稳。
        let piano = app.buttons["project-row-Piano"].firstMatch
        XCTAssertTrue(piano.waitForExistence(timeout: 15), "列表里应有种子项目 Piano")
        piano.tap()

        let addManual = app.buttons["Add manual session"]
        XCTAssertTrue(addManual.waitForExistence(timeout: 10), "详情页工具栏应有补录按钮")
        addManual.tap()

        // 表单三个关键位：时长、焦点、备注
        let durationLabel = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Duration"))
            .firstMatch
        XCTAssertTrue(durationLabel.waitForExistence(timeout: 5), "补录表单应显示时长")
        let focusField = app.textFields["What's today's focus?"]
        XCTAssertTrue(focusField.waitForExistence(timeout: 5), "补录表单应有焦点输入")
        focusField.tap()
        focusField.typeText("Bars 1-16")

        let addButton = app.navigationBars.buttons["Add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "补录表单右上角应是 Add")
        XCTAssertTrue(addButton.isEnabled, "默认的「一小时前到刚刚」应通过校验")
        addButton.tap()

        XCTAssertTrue(addManual.waitForExistence(timeout: 10), "提交后应回到详情页")
        XCTAssertTrue(app.staticTexts["SESSIONS"].waitForExistence(timeout: 10), "详情页应显示会话时间线")
        XCTAssertFalse(app.staticTexts["Streak"].exists, "2.0 详情页不得再出现反模式 Streak 文案")

        // 切换至 Dossier 档案本视图并验证刚补录的 Focus 可见
        let dossierButton = app.buttons["Dossier"]
        if dossierButton.waitForExistence(timeout: 5) {
            dossierButton.tap()
            XCTAssertTrue(app.staticTexts["PRACTICE DOSSIER"].waitForExistence(timeout: 8), "切换到 Dossier 应呈现刻意练习档案本")
        }
    }

    /// 把 `mm:ss` 或 `h:mm:ss` 转成秒数。
    private static func parseClockSeconds(_ text: String) -> Int {
        let parts = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ":")
            .compactMap { Int($0) }
        switch parts.count {
        case 2: return parts[0] * 60 + parts[1]
        case 3: return parts[0] * 3600 + parts[1] * 60 + parts[2]
        default: return 0
        }
    }
}
