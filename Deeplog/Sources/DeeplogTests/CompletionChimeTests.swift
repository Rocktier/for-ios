import XCTest
import AVFoundation
@testable import DeeplogApp

/// 到点提示音的机器可验部分：默认关、开关读得到、合成缓冲不是静音。
///
/// 为什么要它：这条功能是 1.4 新加的，默认关闭，绝大多数测试都不会走到。
/// 一旦某次「顺手简化」把包络系数改成 0 或帧数写错，CI 全绿、App 不崩，
/// 只有开了开关的人到点听不到声音——这种静音回归没有真机就只能靠缓冲断言兜住。
/// 真实听感（音量、音色是否招人烦）仍要真机。
@MainActor
final class CompletionChimeTests: XCTestCase {
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: CompletionChime.defaultsKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: CompletionChime.defaultsKey)
        super.tearDown()
    }

    func testDefaultSwitchIsOff() {
        XCTAssertFalse(CompletionChime.isEnabled, "提示音默认必须关：计时器突然出声是最招人烦的失礼")
    }

    func testSwitchIsReadFromDefaults() {
        UserDefaults.standard.set(true, forKey: CompletionChime.defaultsKey)
        XCTAssertTrue(CompletionChime.isEnabled)

        UserDefaults.standard.set(false, forKey: CompletionChime.defaultsKey)
        XCTAssertFalse(CompletionChime.isEnabled)
    }

    func testChimeBufferIsNonSilent() throws {
        let buffer = try XCTUnwrap(CompletionChime.shared.makeChimeBuffer(), "合成缓冲不能为 nil")
        let sampleRate = buffer.format.sampleRate
        XCTAssertEqual(sampleRate, 44_100, accuracy: 0.5)

        let duration = Double(buffer.frameLength) / sampleRate
        XCTAssertEqual(duration, 0.6, accuracy: 0.01, "一条清响应当约 600ms，太长会拖住收尾手感")

        let channel = try XCTUnwrap(buffer.floatChannelData?[0], "缺少单声道数据")
        var peak: Float = 0
        for frame in 0..<Int(buffer.frameLength) {
            peak = max(peak, abs(channel[frame]))
        }
        XCTAssertGreaterThan(peak, 0.05, "峰值接近 0 等于静音回归")
        XCTAssertLessThanOrEqual(peak, 0.5 + 0.001, "包络上限 0.5，超过会削波")
    }

    func testPlayIfEnabledStaysSilentAndSafeWhenOff() {
        // 开关关着：不建音频会话、不启动引擎，纯 no-op，绝不能崩
        CompletionChime.shared.playIfEnabled()
        XCTAssertFalse(CompletionChime.isEnabled)
    }
}
