import CoreHaptics
import UIKit

/// 时间轴机械棘轮反馈。CoreHaptics 不可用时回落到 light impact。
/// 全部触发点由调用方受 accessibilityReduceMotion 守卫（本类保持无状态副作用）。
@MainActor
final class GlyphHaptics {
    private var engine: CHHapticEngine?
    private let canPlayDetailed: Bool

    init() {
        canPlayDetailed = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        guard canPlayDetailed else { return }
        engine = try? CHHapticEngine()
        do { try engine?.start() } catch { engine = nil }
    }

    func ratchet() {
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
