import XCTest
@testable import DeeplogApp

/// 「持续动画在 UI 测试里必须关掉」这条闸门。
///
/// 背景：自由计时轨道的呼吸用的是 `repeatForever`。XCUITest 每次交互前要等 App
/// 进入空闲状态，而 `repeatForever` 的动画永远不结束——走查 18 屏 + 一轮点击测试
/// 会因此被拖着走，偶发超时也多半出在这里。所以 `AmbientMotion.isUITesting`
/// 为真时不启动呼吸。
///
/// 这条测试守的是那个判定的边界：项目的 UI 测试固定传 `-uiTest*` 前缀参数，
/// 只要前缀认得对，呼吸在生产路径就照常、在测试路径就静默。
final class AmbientMotionTests: XCTestCase {

    func testAnyUITestPrefixedArgumentDisablesAmbientMotion() {
        XCTAssertTrue(AmbientMotion.isUITesting(arguments: ["-uiTestSeed"]))
        XCTAssertTrue(AmbientMotion.isUITesting(arguments: ["-uiTestSkipOnboarding", "-AppleLanguages", "(en)"]))
        XCTAssertTrue(AmbientMotion.isUITesting(arguments: ["-uiTestDynamicType", "accessibility5"]))
    }

    func testProductionLaunchArgumentsKeepAmbientMotionOn() {
        XCTAssertFalse(AmbientMotion.isUITesting(arguments: []))
        // 正常启动可能带的东西一律不算：语言/地区覆盖、备份回滚开关
        XCTAssertFalse(
            AmbientMotion.isUITesting(
                arguments: ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-legacyStore"]
            )
        )
        // 只认完整前缀，不能因为参数里出现 uiTest 就误关
        XCTAssertFalse(AmbientMotion.isUITesting(arguments: ["-uiTestingDisable"]))
    }

    /// 本项目 UI 测试真正用到的每一个参数都要被认出来。
    /// 这张清单是从 `Sources/DeeplogUITests/` 与 `DeeplogApp.swift` 里抄的，
    /// 以后新加一个 `-uiTestXxx` 忘了登记，呼吸就会在那个流程里转起来。
    func testEveryProjectUITestArgumentIsRecognized() {
        let arguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding",
            "-uiTestPaywall",
            "-uiTestCompletion",
            "-uiTestEntitlementProbe",
            "-uiTestDynamicType",
        ]
        for argument in arguments {
            XCTAssertTrue(
                AmbientMotion.isUITesting(arguments: [argument]),
                "\(argument) 没被认成 UI 测试参数，持续动画会在该流程里照常运行"
            )
        }
    }
}
