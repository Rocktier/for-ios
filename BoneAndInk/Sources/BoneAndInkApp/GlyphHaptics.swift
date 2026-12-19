import CoreHaptics
import UIKit

/// 时间轴机械棘轮反馈。CoreHaptics 不可用时回落到 light impact。
/// 全部触发点由调用方受 accessibilityReduceMotion 守卫（本类保持无状态副作用）。
///
/// 单例：`CHHapticEngine` 是有状态的系统资源，SwiftUI 每次重建视图 body 都会重新初始化
/// 存在属性里的实例——每帧建引擎再 start() 会把一次棘轮压成一串抖动，也会耗尽引擎配额。
@MainActor
final class GlyphHaptics: Sendable {
    static let shared = GlyphHaptics()

    private var engine: CHHapticEngine?
    private var lastRatchet: TimeInterval = 0
    private let canPlayDetailed: Bool

    private init() {
        canPlayDetailed = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        guard canPlayDetailed else { return }
        engine = try? CHHapticEngine()
        // 来电/切后台会停引擎，不重启就再没有反馈。resetHandler 在非隔离线程回调，须跳回 MainActor。
        engine?.resetHandler = { [weak self] in
            Task { @MainActor in self?.restartEngine() }
        }
        restartEngine()
    }

    private func restartEngine() {
        do { try engine?.start() } catch { engine = nil }
    }

    func ratchet() {
        // 棘轮是「换档」反馈，不是触摸噪声：80ms 内的重复请求一律丢弃，
        // 快速跨档仍能听到每一声，但滑杆末端抖动不会连成一片。
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastRatchet > 0.08 else { return }
        lastRatchet = now
        guard canPlayDetailed, let engine else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return
        }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35)
            ],
            relativeTime: 0
        )
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []),
              let player = try? engine.makePlayer(with: pattern) else { return }
        try? player.start(atTime: 0)
    }
}
