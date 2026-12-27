import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// 跨平台轻量触觉反馈（macOS 下为空操作，保证 All2MDUI 包可直接 swift build）
@MainActor
public enum MDHaptics {
    public static func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    public static func light() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

/// 带唯一令牌的块跳转目标：解决重复点击同一问题块时 SwiftUI onChange 不触发的问题
public struct MDJumpTarget: Equatable, Sendable {
    public let blockIndex: Int
    public let nonce: UUID

    public init(blockIndex: Int, nonce: UUID = UUID()) {
        self.blockIndex = blockIndex
        self.nonce = nonce
    }
}
