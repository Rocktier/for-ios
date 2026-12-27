import Foundation
import DeeplogCore

/// 克制本地计数索评策略（零废弃 API，配合 SwiftUI `@Environment(\.requestReview)`）：
/// - 满足以下任一条件且距上次弹窗 ≥ 120 天时返回 true：
///   1. 累计完成第 3 次 ≥ 25 分钟、未中断的 Deep Mode；
///   2. 累计完成第 5 次 ≥ 15 分钟的普通自由练习会话（让不使用 Deep Mode 的用户也可被触达）。
@MainActor
enum ReviewGate {
    private static let deepCountKey = "deeplog.review.deepModeCount"
    private static let regularCountKey = "deeplog.review.regularCount"
    private static let lastPromptKey = "deeplog.review.lastPromptDate"
    private static let cooldownSeconds: TimeInterval = 120 * 24 * 3600

    /// 兼容旧调用点；返回 true 表示视图层应调用 SwiftUI `requestReview()`。
    @discardableResult
    static func recordDeepMode(_ session: PracticeSession, now: Date = Date()) -> Bool {
        recordSession(session, now: now)
    }

    @discardableResult
    static func recordSession(_ session: PracticeSession, now: Date = Date()) -> Bool {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return false }
        let defaults = UserDefaults.standard

        var shouldTrigger = false
        if session.deepMode {
            guard session.accumulatedSeconds >= 25 * 60, session.leftAppAt == nil else { return false }
            let count = defaults.integer(forKey: deepCountKey) + 1
            defaults.set(count, forKey: deepCountKey)
            if count == 3 { shouldTrigger = true }
        } else {
            guard session.accumulatedSeconds >= 15 * 60 else { return false }
            let count = defaults.integer(forKey: regularCountKey) + 1
            defaults.set(count, forKey: regularCountKey)
            if count == 5 { shouldTrigger = true }
        }

        guard shouldTrigger else { return false }
        if let last = defaults.object(forKey: lastPromptKey) as? Date,
           now.timeIntervalSince(last) < cooldownSeconds {
            return false
        }
        defaults.set(now, forKey: lastPromptKey)
        return true
    }
}
