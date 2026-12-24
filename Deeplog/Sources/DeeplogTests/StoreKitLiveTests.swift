import XCTest
import StoreKit
import StoreKitTest
@testable import DeeplogApp

/// 「StoreKit 真给不给」这一层：跑**真实** StoreKit 测试会话，不再注入快照。
///
/// 为什么单独一个 job：`SKTestSession` 在 iOS 26.x 模拟器上整体不可用
/// （`buyProduct` 抛 `notEntitled`，`allTransactions()` 报 `SKInternalErrorDomain Code=3`，
/// Apple FB23566876 / [thread 836842](https://developer.apple.com/forums/thread/836842)）。
/// Apple 论坛给的环境事实：**iOS 18.6 模拟器可用，iOS 26.5 起 CLI 不再把 scheme 里的
/// StoreKit 配置推进 storekitd**（[thread 836842 回复](https://developer.apple.com/forums/thread/836842)）。
/// 所以这套用例只在 iOS 18.6 模拟器上跑（CI job `storekit-live`）。
///
/// 覆盖：
/// 1. 真买 → 解锁（判定层之外的「StoreKit 到底交不交记录」）
/// 2. 清掉本地交易 → 重新判定 → 不再解锁（等价退款/撤销后的真相来源）
/// 3. 卸载式重装（清空本地 key）→ 恢复购买仍解锁
@MainActor
final class StoreKitLiveTests: XCTestCase {
    private var session: SKTestSession!

    override func setUpWithError() throws {
        session = try SKTestSession(configurationFileNamed: "Configuration")
        session.disableDialogs = true
        session.clearTransactions()
        UserDefaults.standard.removeObject(forKey: "firstLaunchDate")
        UserDefaults.standard.removeObject(forKey: "proUnlocked")
    }

    override func tearDownWithError() throws {
        session?.clearTransactions()
        session = nil
    }

    func testLivePurchaseUnlocks() async throws {
        let manager = StoreManager()
        await manager.configure(loadProduct: false)
        XCTAssertFalse(manager.state == .purchased, "新装不应已解锁")

        try await session.buyProduct(identifier: StoreManager.productID)
        await refreshUntilPurchased(manager)

        XCTAssertEqual(manager.state, .purchased, "真实购买后必须解锁")
        XCTAssertTrue(manager.isUnlocked)
    }

    func testClearedTransactionsStopUnlocking() async throws {
        print("LIVE-STEP: configure manager")
        let manager = StoreManager()
        await manager.configure(loadProduct: false)
        print("LIVE-STEP: buy")
        try await session.buyProduct(identifier: StoreManager.productID)
        print("LIVE-STEP: refresh after buy")
        await refreshUntilPurchased(manager)
        XCTAssertEqual(manager.state, .purchased)

        // 撤销/退款之后 StoreKit 不再交这条记录：本地任何标记都不该继续放行
        print("LIVE-STEP: clear transactions")
        session.clearTransactions()
        print("LIVE-STEP: refresh after clear")
        await manager.refreshEntitlement()
        XCTAssertNotEqual(manager.state, .purchased, "没有交易就不能再算已购")
    }

    func testPurchaseSurvivesFreshInstall() async throws {
        try await session.buyProduct(identifier: StoreManager.productID)

        // 模拟卸载重装：清掉 App 自己写的 key，再起一个新的 manager。
        // StoreKit 侧不做任何清理——重装的语义就是「App 忘了，App Store 还记得」。
        UserDefaults.standard.removeObject(forKey: "firstLaunchDate")
        let fresh = StoreManager()
        await fresh.configure(loadProduct: false)
        await refreshUntilPurchased(fresh)
        XCTAssertEqual(fresh.state, .purchased, "重装后靠 StoreKit 记录恢复解锁")
    }

    /// 首次唤醒 storekitd 后交易入列在冷启动时可能需 60–75 秒，用 300 秒总窗轮询兜底。
    ///
    /// 为什么从 90 秒提到 180 秒：2026-12-07 CI 实测，`testClearedTransactionsStopUnlocking`
    /// 恰好是套件里第一个跑的用例，要为整个 storekitd 付冷启动账（configure 15s + 买 3s），
    /// 冷态下 90 秒窗口仍拿不到交付，用例被 120 秒 allowance 掐在断言上；
    /// 同一用例在热态（后面 `testLivePurchaseUnlocks` 只花 2.5 秒）说明不是产品问题。
    /// 2026-12-24 CI 复测冷启动 188 秒仍未交付（上一轮绿跑也贴着 180.8 秒），180 秒窗过紧；
    /// 再放宽到 300 秒并把 CI 的 allowance 提到 360 秒，冷启动就有真实余量。
    private func refreshUntilPurchased(_ manager: StoreManager,
                                      timeout: TimeInterval = 300) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            await manager.refreshEntitlement()
            if manager.state == .purchased { return }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }
}
