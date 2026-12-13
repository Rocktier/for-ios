import StoreKit
import Observation

/// StoreKit 2 非消耗型买断 + 3 天端内试用 + 恢复购买（R2Q5：克制版付费墙的后端）。
/// 试用判断基于首启日期（UserDefaults），买断以 Transaction.currentEntitlements 为准。
@MainActor
@Observable
final class StoreManager {
    enum Entitlement {
        case unknown
        case free
        case trialing
        case expired
        case purchased

        /// 稳定字面量，给 UI 探针与日志用。改字符串等于改断言。
        var probeName: String {
            switch self {
            case .unknown: return "unknown"
            case .free: return "free"
            case .trialing: return "trialing"
            case .expired: return "expired"
            case .purchased: return "purchased"
            }
        }
    }

    static let productID = "com.rocktier.deeplog.pro"

    private(set) var state: Entitlement = .unknown
    private(set) var product: Product?
    private(set) var lastError: String?

    private let trialKey = "firstLaunchDate"
    /// 1.0 遗留的本地解锁标记。**只读不写**，见 `refreshEntitlement()` 里的说明。
    /// key 字面量必须保持 `proUnlocked`，改名就读不到老用户的既有数据了。
    private let legacyUnlockKey = "proUnlocked"

    /// 交易从哪来。生产是 StoreKit，测试可以注入固定快照。
    private let entitlements: EntitlementSource

    init(entitlements: EntitlementSource = StoreKitEntitlementSource()) {
        self.entitlements = entitlements
    }

    var isUnlocked: Bool { state == .purchased || state == .trialing }

    /// 尚未开启过 3 天试用，且未买断。
    var canStartTrial: Bool { state == .free }

    /// 按需激活 3 天免费试用（首次触发 Pro 入口由用户主动开启）。
    func startTrial() {
        guard state != .purchased else { return }
        guard UserDefaults.standard.object(forKey: trialKey) == nil else { return }
        UserDefaults.standard.set(Date(), forKey: trialKey)
        state = .trialing
    }

    /// 试用剩余整天数（trialing 时非 nil）。付费墙一行小字用，不打断。
    var trialDaysLeft: Int? {
        guard state == .trialing else { return nil }
        let first = UserDefaults.standard.object(forKey: trialKey) as? Date ?? Date()
        let remaining = 3 - Int(Date().timeIntervalSince(first) / 86400)
        return max(0, remaining)
    }

    /// 同步注入测试用本地状态，避免首屏界面等 StoreKit XPC 返回前就出现不一致状态。
    func applyUITestFlags() {
        if ProcessInfo.processInfo.arguments.contains("-uiTestResetStore") {
            UserDefaults.standard.removeObject(forKey: trialKey)
            UserDefaults.standard.removeObject(forKey: legacyUnlockKey)
        }
        if ProcessInfo.processInfo.arguments.contains("-uiTestTrialExpired") {
            UserDefaults.standard.set(Date().addingTimeInterval(-4 * 86400), forKey: trialKey)
        }
        // 仅依据本地标记先定初始试用/遗留状态，后续 refreshEntitlement 再以交易为准
        if UserDefaults.standard.bool(forKey: legacyUnlockKey) {
            state = .purchased
            return
        }
        guard let first = UserDefaults.standard.object(forKey: trialKey) as? Date else {
            state = .free
            return
        }
        state = Date().timeIntervalSince(first) < 3 * 86400 ? .trialing : .expired
    }

    func configure(loadProduct: Bool = true) async {
        applyUITestFlags()
        await refreshEntitlement()
        // 后台监听购买状态变化（退款 / 家庭共享 / 跨设备同步）
        Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update,
                   transaction.productID == Self.productID {
                    await transaction.finish()
                    await self.refreshEntitlement()
                }
            }
        }
        if loadProduct {
            product = await fetchProduct(timeoutSeconds: 10)
        }
    }

    /// 硬超时拉取商品：保证在 PaywallTapUITests 15 秒反馈窗内必定返回（不因底层 XPC 挂死拖垮）。
    private func fetchProduct(timeoutSeconds: UInt64 = 10) async -> Product? {
        let productID = Self.productID
        return await withHardTimeout(seconds: timeoutSeconds, fallback: nil) {
            try? await Product.products(for: [productID]).first
        }
    }

    func refreshEntitlement() async {
        let records = await entitlements.currentEntitlements()
        // 撤销过的记录即使混在列表里也不算数。
        var purchased = records.contains {
            $0.productID == Self.productID && !$0.isRevoked
        }
        // 1.0 遗留标记只读：那批用户装的是没有可用 IAP 的版本，App Store 侧
        // 查不到交易，只能靠这个本地标记兜住。但**绝不能在 purchase() 里写它**——
        // 写了就等于把「已购」永久刻在本地，退款（revocationDate 置位、
        // currentEntitlements 变空）也撤不回来。1.1 起新购买一律以 StoreKit 为准。
        if UserDefaults.standard.bool(forKey: legacyUnlockKey) {
            purchased = true
        }
        if purchased {
            state = .purchased
            return
        }
        guard let first = UserDefaults.standard.object(forKey: trialKey) as? Date else {
            state = .free
            return
        }
        state = Date().timeIntervalSince(first) < 3 * 86400 ? .trialing : .expired
    }

    enum PurchaseError: LocalizedError {
        case productUnavailable

        var errorDescription: String? {
            // 这句会经 error.localizedDescription 进付费墙 alert 正文，
            // 是纯文案（不是系统错误），必须在取值处查表。
            String(localized: "Unable to reach the App Store. Please check your connection and try again.")
        }
    }

    func purchase() async throws {
        if product == nil {
            product = await fetchProduct(timeoutSeconds: 10)
        }
        guard let product else {
            throw PurchaseError.productUnavailable
        }
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            if case .verified(let transaction) = verification {
                await transaction.finish()
                // 不在本地置位、也不直接改 state：state 的唯一来源是
                // refreshEntitlement() 扫出来的交易。这样「解锁」永远等于
                // 「App Store 侧真的有一笔有效交易」，退款/撤销能自然同步回来。
                await refreshEntitlement()
            }
        case .userCancelled, .pending:
            break
        @unknown default:
            break
        }
    }

    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlement()
    }
}
