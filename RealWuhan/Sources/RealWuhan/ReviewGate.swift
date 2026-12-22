import Foundation
import StoreKit
import UIKit

/// 本地计数索评：看完一次打车救命卡、退出时触发，不追踪。
@MainActor
enum ReviewGate {
    private static let key = "realwuhan.review.taxiCard"

    static func recordTaxiCardUsed() {
        #if DEBUG
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        #endif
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
