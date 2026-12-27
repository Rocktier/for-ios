import Foundation
import StoreKit
import Observation

/// StoreKit 2 权益真值：只认 `Transaction.currentEntitlements`，不写任何本地解锁标记。
@MainActor
@Observable
final class StoreManager {
    static let productID = "com.rocktier.boneandink.pro"

    private(set) var product: Product?
    private(set) var isUnlocked = false
    private(set) var lastError: String?

    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refreshEntitlement()
            }
        }
    }

    func configure() async {
        await loadProduct()
        await refreshEntitlement()
    }

    func loadProduct() async {
        lastError = nil
        do {
            product = try await withTimeout(10) {
                try await Product.products(for: [StoreManager.productID]).first
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func purchase() async {
        lastError = nil
        if product == nil {
            await loadProduct()
        }
        guard let product else {
            lastError = "Product is not available yet."
            return
        }
        do {
            let result = try await withTimeout(30) { try await product.purchase() }
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlement()
                }
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func restore() async {
        lastError = nil
        do {
            try await withTimeout(30) { try await AppStore.sync() }
            await refreshEntitlement()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshEntitlement() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isUnlocked = unlocked
    }
}

private enum StoreTimeout: LocalizedError {
    case expired
    var errorDescription: String? { "StoreKit request timed out." }
}

private actor TimeoutGate {
    private var claimed = false
    func claim() -> Bool {
        guard !claimed else { return false }
        claimed = true
        return true
    }
}

private func withTimeout<T: Sendable>(
    _ seconds: Double,
    _ work: @escaping @Sendable () async throws -> T
) async throws -> T {
    let gate = TimeoutGate()
    return try await withCheckedThrowingContinuation { continuation in
        Task {
            do {
                let value = try await work()
                if await gate.claim() { continuation.resume(returning: value) }
            } catch {
                if await gate.claim() { continuation.resume(throwing: error) }
            }
        }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if await gate.claim() { continuation.resume(throwing: StoreTimeout.expired) }
        }
    }
}
