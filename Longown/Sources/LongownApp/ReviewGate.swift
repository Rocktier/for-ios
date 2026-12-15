import Foundation
import StoreKit
import UIKit

/// 本地计数索评：不追踪、不上报，只在第一次善终时触发一次。
@MainActor
enum ReviewGate {
    private static let key = "longown.review.retired"

    static func recordFirstRetire() {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        request()
    }

    private static func request() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}
