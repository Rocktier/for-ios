import Foundation
import StoreKit
import UIKit

/// 本地计数索评：首次打开打车救命卡后触发一次，不追踪。
@MainActor
enum ReviewGate {
    private static let key = "realwuhan.review.taxiCard"

    static func recordTaxiCardUsed() {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}
