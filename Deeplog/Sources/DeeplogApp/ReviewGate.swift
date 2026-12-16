import Foundation
import DeeplogCore
import StoreKit
import UIKit

/// 本地计数索评：第 3 次完成的 ≥25 分钟、未中断 Deep Mode 后触发一次。
@MainActor
enum ReviewGate {
    private static let countKey = "deeplog.review.deepModeCount"

    static func recordDeepMode(_ session: PracticeSession) {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        guard session.deepMode, session.accumulatedSeconds >= 25 * 60, session.leftAppAt == nil else { return }
        let count = UserDefaults.standard.integer(forKey: countKey) + 1
        UserDefaults.standard.set(count, forKey: countKey)
        guard count == 3 else { return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}
