import Foundation
import Observation
import StoreKit

/// Minimal entitlement record. A revoked transaction never counts as owned.
public struct MDEntitlementRecord: Sendable, Equatable {
    public let productID: String
    public let isRevoked: Bool

    public init(productID: String, isRevoked: Bool = false) {
        self.productID = productID
        self.isRevoked = isRevoked
    }
}

/// Injectable truth source: tests drive owned / not owned / revoked without StoreKit.
public protocol MDEntitlementSource: Sendable {
    func currentEntitlements() async -> [MDEntitlementRecord]
}

private actor MDTimeoutResumeGate<Value: Sendable> {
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

public func withMDHardTimeout<Value: Sendable>(
    seconds: UInt64,
    fallback: Value,
    operation: @escaping @Sendable () async -> Value
) async -> Value {
    let gate = MDTimeoutResumeGate<Value>()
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

public struct StoreKitMDEntitlementSource: MDEntitlementSource {
    public init() {}

    public func currentEntitlements() async -> [MDEntitlementRecord] {
        await withMDHardTimeout(seconds: 10, fallback: []) {
            var records: [MDEntitlementRecord] = []
            for await result in Transaction.currentEntitlements {
                guard case .verified(let transaction) = result else { continue }
                records.append(
                    MDEntitlementRecord(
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
public final class MDStoreManager {
    public enum Entitlement: String, Sendable {
        case unknown
        case free
        case purchased
    }

    public static let productID = "com.rocktier.md4ai.pro"

    public private(set) var state: Entitlement = .unknown
    public private(set) var product: Product?
    public private(set) var lastError: String?

    private let entitlements: any MDEntitlementSource
    private var updatesTask: Task<Void, Never>?

    public init(entitlements: any MDEntitlementSource = StoreKitMDEntitlementSource()) {
        self.entitlements = entitlements
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-uiTestUnlockPro") {
            state = .purchased
        }
        #endif
    }

    public var isUnlocked: Bool { state == .purchased }
    public var displayPrice: String { product?.displayPrice ?? "$9.99" }

    public func configure(loadProduct: Bool = true) async {
        await refreshEntitlement()
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                for await update in Transaction.updates {
                    guard let self else { return }
                    if case .verified(let transaction) = update,
                       transaction.productID == Self.productID {
                        await transaction.finish()
                        await self.refreshEntitlement()
                    }
                }
            }
        }
        if loadProduct && product == nil {
            product = await fetchProduct()
        }
    }

    private func fetchProduct(timeoutSeconds: UInt64 = 6) async -> Product? {
        let id = Self.productID
        return await withMDHardTimeout(seconds: timeoutSeconds, fallback: nil) {
            try? await Product.products(for: [id]).first
        }
    }

    public func refreshEntitlement() async {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-uiTestUnlockPro") {
            state = .purchased
            return
        }
        #endif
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
        lastError = nil
        if product == nil { product = await fetchProduct() }
        guard let product else {
            lastError = PurchaseError.productUnavailable.localizedDescription
            throw PurchaseError.productUnavailable
        }
        do {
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
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    public func restore() async throws {
        lastError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlement()
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }
}
