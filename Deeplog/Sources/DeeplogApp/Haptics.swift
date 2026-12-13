import UIKit

/// 触觉语义（1.3）：同一个物理动作永远给同一种反馈，克制、可预测。
///
/// 约定（改之前先读这段）：
/// - 开始 = 刚性轻击：动作「落定」了，很实。
/// - 暂停 = 软阻尼：动作「松开了」。
/// - 完成 = 成功脉冲：一次确认，不做三连击庆祝（无焦虑帐本）。
/// - 里程碑 = 单次刚性重击 + 轻震，只在跨档那一下出现。
/// - 选择 = 刻度：拖拽排序、分段控件、主题网格这类「换档」。
///
/// `UIFeedbackGenerator` 自身遵循系统「系统触感反馈」开关，App 不再单开设置。
@MainActor
enum Haptics {
    enum Cue {
        case start
        case pause
        case complete
        case milestone
        case selection
    }

    static func play(_ cue: Cue) {
        switch cue {
        case .start:
            impact(.rigid, intensity: 0.9)
        case .pause:
            impact(.soft, intensity: 0.6)
        case .complete:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .milestone:
            impact(.heavy, intensity: 1.0)
            // 第二下轻震只做「这是里程碑」的区分，不做庆祝编排。
            // 用 Task 而不是 DispatchQueue：闭包要回到 MainActor 才能调 impact，
            // 否则 Swift 6 会报「在非隔离上下文调用主线程隔离方法」。
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                impact(.light, intensity: 0.7)
            }
        case .selection:
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        }
    }

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }
}

extension Haptics {
    /// 排序拖拽的「选中」刻度：只在真的进入排序态时响一次。
    static func selectionTick() {
        play(.selection)
    }
}
