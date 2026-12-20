import Foundation
import Observation
import StoreKit

/// Minimal entitlement record. A revoked transaction never counts as owned.
public struct EntitlementRecord: Sendable, Equatable {
    public let productID: String
    public let isRevoked: Bool

    public init(productID: String, isRevoked: Bool = false) {
        self.productID = productID
        self.isRevoked = isRevoked
    }
}

/// Injectable truth source: tests drive "owned / not owned / revoked" without StoreKit.
public protocol EntitlementSource: Sendable {
    func currentEntitlements() async -> [EntitlementRecord]
}

/// Unstructured hard timeout. `withTaskGroup` waits forever if StoreKit XPC hangs.
private actor TimeoutResumeGate<Value: Sendable> {
    private var continuation: CheckedContinuation<Value, Never>?
    private var resolved = false

    func register(_ continuation: CheckedContinuation<Value, Never>) {
        guard !resolved else { return }
        self.continuation = continuation
    }

    func finish(_ value: Value) {
        guard !resolved else { return }
        resolved = true
        continuation?.resume(returning: value)
        continuation = nil
    }
}

public func withHardTimeout<Value: Sendable>(
    seconds: UInt64,
    fallback: Value,
    operation: @escaping @Sendable () async -> Value
) async -> Value {
    let gate = TimeoutResumeGate<Value>()
    return await withCheckedContinuation { continuation in
        Task {
            await gate.register(continuation)
            Task.detached {
                await gate.finish(await operation())
            }
            Task.detached {
                try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                await gate.finish(fallback)
            }
        }
    }
}

public struct StoreKitEntitlementSource: EntitlementSource {
    public init() {}

    public func currentEntitlements() async -> [EntitlementRecord] {
        await withHardTimeout(seconds: 15, fallback: []) {
            var records: [EntitlementRecord] = []
            for await result in Transaction.currentEntitlements {
                guard case .verified(let transaction) = result else { continue }
                records.append(
                    EntitlementRecord(
                        productID: transaction.productID,
                        isRevoked: transaction.revocationDate != nil
                    )
                )
            }
            return records
        }
    }
}

/// One-time purchase. No trial, no subscription, no UserDefaults unlock flag.
@MainActor
@Observable
public final class StoreManager {
    public enum Entitlement: String, Sendable {
        case unknown
        case free
        case purchased
    }

    public static let productID = "com.rocktier.longown.pro"

    public private(set) var state: Entitlement = .unknown
    public private(set) var product: Product?
    public private(set) var lastError: String?
    /// 商品实际扣款币种（ISO 4217）。StoreKit 只给数字价，示例数据要落库就得自己取币种，
    /// 否则日元用户的「Longown Pro」会挂着美元符号。
    public private(set) var productCurrencyCode: String?

    public var productAmount: Double? {
        guard let product else { return nil }
        return NSDecimalNumber(decimal: product.price).doubleValue
    }

    private let entitlements: any EntitlementSource

    public init(entitlements: any EntitlementSource = StoreKitEntitlementSource()) {
        self.entitlements = entitlements
    }

    public var isUnlocked: Bool { state == .purchased }

    public func configure(loadProduct: Bool = true) async {
        await refreshEntitlement()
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
            product = await fetchProduct()
            productCurrencyCode = await Self.resolveCurrencyCode()
        }
    }

    /// 扣款币种跟的是 App Store storefront，而不是设备区域设置——出国或改过区就会分叉，
    /// 所以先问 `Storefront`，取不到才退回设备币种。
    private static func resolveCurrencyCode() async -> String? {
        let region = await Storefront.current?.countryCode
        if let region,
           let code = NSLocale(localeIdentifier: "en_\(region)").object(forKey: .currencyCode) as? String {
            return code
        }
        return NSLocale(localeIdentifier: Locale.current.identifier).object(forKey: .currencyCode) as? String
    }

    private func fetchProduct(timeoutSeconds: UInt64 = 10) async -> Product? {
        let id = Self.productID
        return await withHardTimeout(seconds: timeoutSeconds, fallback: nil) {
            try? await Product.products(for: [id]).first
        }
    }

    public func refreshEntitlement() async {
        let records = await entitlements.currentEntitlements()
        let owned = records.contains {
            $0.productID == Self.productID && !$0.isRevoked
        }
        state = owned ? .purchased : .free
    }

    public enum PurchaseError: LocalizedError {
        case productUnavailable

        public var errorDescription: String? {
            String(localized: "Unable to reach the App Store. Please check your connection and try again.")
        }
    }

    public func purchase() async throws {
        if product == nil { product = await fetchProduct() }
        guard let product else { throw PurchaseError.productUnavailable }
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            if case .verified(let transaction) = verification {
                await transaction.finish()
                // State comes only from currentEntitlements — refunds revoke naturally.
                await refreshEntitlement()
            }
        case .userCancelled, .pending:
            break
        @unknown default:
            break
        }
    }

    public func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlement()
    }
}
