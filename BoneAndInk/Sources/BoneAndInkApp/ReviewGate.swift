import Foundation
import StoreKit
import UIKit

/// 本地计数索评：看过 5 个不同汉字并分享过 1 次后触发一次；不追踪、不上报。
@MainActor
enum ReviewGate {
    private static let viewedKey = "boneandink.review.viewedGlyphs"
    private static let shareKey = "boneandink.review.shareCount"

    static func recordGlyphViewed(_ id: String) {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        var viewed = Set(UserDefaults.standard.stringArray(forKey: viewedKey) ?? [])
        viewed.insert(id)
        UserDefaults.standard.set(Array(viewed), forKey: viewedKey)
        requestIfReady(viewedCount: viewed.count)
    }

    static func recordShare() {
        guard !ProcessInfo.processInfo.arguments.contains("-uiTest") else { return }
        let shares = UserDefaults.standard.integer(forKey: shareKey) + 1
        UserDefaults.standard.set(shares, forKey: shareKey)
        let viewed = Set(UserDefaults.standard.stringArray(forKey: viewedKey) ?? [])
        requestIfReady(viewedCount: viewed.count)
    }

    private static func requestIfReady(viewedCount: Int) {
        let shares = UserDefaults.standard.integer(forKey: shareKey)
        guard viewedCount >= 5, shares >= 1 else { return }
        guard !UserDefaults.standard.bool(forKey: "boneandink.review.requested") else { return }
        UserDefaults.standard.set(true, forKey: "boneandink.review.requested")
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}
