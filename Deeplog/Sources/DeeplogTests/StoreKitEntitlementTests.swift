import StoreKit
import StoreKitTest
import XCTest

@testable import DeeplogApp

/// Deeplog Pro 的 entitlement 判定。
///
/// **测的是我们怎么判，不是 StoreKit 怎么给。** 交易由 `EntitlementSource` 注入，
/// 所以「有交易 / 没交易 / 交易被撤销」三种输入都能在模拟器上跑起来。
///
/// 为什么不走真购买：iOS 26 模拟器的 StoreKit 测试子系统整体不可用。
/// 2026-12-01 起多次实测——`SKTestSession.buyProduct` 抛
/// `StoreKitError.notEntitled`（Apple FB23566876，工程师确认 iOS 26.6 真机修复），
/// 退到 UI 测试进程里建 session 也无解：`allTransactions()` 报
/// `SKInternalErrorDomain Code=3`（CI run 46840776658）。
/// 造交易这一步在 CI 上做不到，跟我们的代码无关，不该拖住判定逻辑的验证。
///
/// 真机沙盒要补的是另一件事：StoreKit 在真实环境下会不会把这些记录交给我们。
/// 两者互补，缺一不可。
final class StoreKitEntitlementTests: XCTestCase {

    private let trialKey = "firstLaunchDate"
    private let legacyUnlockKey = "proUnlocked"

    override func setUpWithError() throws {
        try super.setUpWithError()
        resetLocalState()
    }

    override func tearDownWithError() throws {
        resetLocalState()
        try super.tearDownWithError()
    }

    // MARK: - 本地配置

    /// 这条必须走真实 StoreKit：验的是 Configuration.storekit 里的商品能被读到，
    /// 读不到就说明打包或配置出了问题（付费墙会退化成没有价格的按钮）。
    @MainActor
    func testLocalConfigurationExposesProduct() async throws {
        let manager = StoreManager()
        await manager.configure()
        let product = try XCTUnwrap(manager.product, "配置里没读到 com.rocktier.deeplog.pro")
        XCTAssertEqual(product.id, StoreManager.productID)
        XCTAssertEqual(product.type, .nonConsumable)
        // 不写死数字：USA 基准价会随定价调整改 Configuration.storekit，
        // 这条验的是「读得到、有价格」，具体数值由配置文件说了算。
        XCTAssertFalse(
            product.displayPrice.isEmpty,
            "价格应来自 Configuration.storekit，实际为空"
        )
    }

    // MARK: - 试用

    @MainActor
    func testFreshInstallStartsFreeWithoutAutoTrial() async {
        let manager = await makeManager()
        XCTAssertTrue(isFree(manager), "新装未触发 Pro 能力前应为 free，实际 \(manager.state)")
        XCTAssertFalse(manager.isUnlocked, "新装未开启试用前 Pro 能力应由付费墙引导开启")
        XCTAssertTrue(manager.canStartTrial, "新装应可随时开启 3 天试用")
        XCTAssertNil(manager.trialDaysLeft, "未开启试用时不应有倒计时")
    }

    @MainActor
    func testStartingTrialUnlocksForThreeDays() async {
        let manager = await makeManager()
        manager.startTrial()
        XCTAssertTrue(isTrialing(manager), "开启试用后应为 trialing，实际 \(manager.state)")
        XCTAssertTrue(manager.isUnlocked, "试用期内应放行")
        XCTAssertFalse(manager.canStartTrial, "已开启过试用不应再次允许开启")
        XCTAssertEqual(manager.trialDaysLeft, 3, "新开启试用剩余整天数应为 3")
    }

    @MainActor
    func testTrialExpiresAfterThreeDays() async {
        UserDefaults.standard.set(Date().addingTimeInterval(-4 * 86_400), forKey: trialKey)

        let manager = await makeManager()
        XCTAssertTrue(isExpired(manager), "过了 3 天试用应为 expired，实际 \(manager.state)")
        XCTAssertFalse(manager.isUnlocked, "试用过期后付费墙必须重新拦住")
        XCTAssertNil(manager.trialDaysLeft, "非试用期不应有剩余天数")
    }

    @MainActor
    func testTrialStillValidOnLastDay() async {
        UserDefaults.standard.set(Date().addingTimeInterval(-2.5 * 86_400), forKey: trialKey)

        let manager = await makeManager()
        XCTAssertTrue(isTrialing(manager), "2.5 天仍在试用期内，实际 \(manager.state)")
        XCTAssertEqual(manager.trialDaysLeft, 1, "剩 0.5 天时整天数应为 1")
    }

    // MARK: - 购买解锁

    /// ① 有有效交易 → 解锁。
    @MainActor
    func testActivePurchaseUnlocks() async {
        let manager = await makeManager(with: [.pro])

        XCTAssertTrue(isPurchased(manager), "有交易应为 purchased，实际 \(manager.state)")
        XCTAssertTrue(manager.isUnlocked)
        XCTAssertNil(manager.trialDaysLeft, "已购买不应再显示试用剩余天数")
    }

    /// 卖的是别的东西，不能顺手把 Deeplog Pro 也解锁了。
    @MainActor
    func testOtherProductDoesNotUnlock() async {
        let manager = await makeManager(with: [
            EntitlementRecord(productID: "com.rocktier.deeplog.somethingelse")
        ])

        XCTAssertFalse(isPurchased(manager), "别的商品不该解锁 Pro，实际 \(manager.state)")
    }

    // MARK: - 重装 / 冷启动

    /// ② 卸载重装：本地什么都能丢，只要 App Store 侧还有交易，就该自动解锁。
    /// 这条同时锁住一个设计约束——entitlement 不许在本地留副本，
    /// 所以每次新建 manager 都等于一次全新安装。
    @MainActor
    func testReinstallRecoversPurchaseFromStore() async {
        resetLocalState()
        XCTAssertFalse(
            UserDefaults.standard.bool(forKey: legacyUnlockKey),
            "这条不应依赖 1.0 遗留标记"
        )

        let reinstalled = await makeManager(with: [.pro])

        XCTAssertTrue(
            isPurchased(reinstalled),
            "重装后应靠交易恢复解锁，实际 \(reinstalled.state)"
        )
    }

    /// 冷启动两次，结果必须一致（不能靠内存里残留的状态）。
    @MainActor
    func testPurchaseSurvivesRelaunch() async {
        let first = await makeManager(with: [.pro])
        XCTAssertTrue(isPurchased(first))

        let second = await makeManager(with: [.pro])
        XCTAssertTrue(isPurchased(second), "重启后应仍为 purchased，实际 \(second.state)")
    }

    /// 重装后如果 App Store 侧也没有交易，就该老实退回去——不能因为
    /// 「以前解锁过」而一直解锁。这是上面那条的反面，防的是过度兜底。
    @MainActor
    func testNoStoreRecordsFallsBackToTrialLogic() async {
        UserDefaults.standard.set(Date().addingTimeInterval(-10 * 86_400), forKey: trialKey)

        let manager = await makeManager(with: [])

        XCTAssertFalse(manager.isUnlocked, "无交易且试用过期应保持锁定，实际 \(manager.state)")
        XCTAssertTrue(isExpired(manager))
    }

    // MARK: - 退款

    /// ④ 退款：`currentEntitlements` 里那条记录消失，解锁必须跟着撤销。
    /// 这条是 1.1 的真 bug——`purchase()` 曾把「已购」写进 UserDefaults，
    /// 导致交易被撤掉后本地标记仍在，用户退款了还能继续用。
    @MainActor
    func testRefundClearsUnlock() async {
        // 试用必须已经过期，否则退款后回落的是 trialing，isUnlocked 仍为 true，
        // 这条就验不出「撤销」了。
        UserDefaults.standard.set(Date().addingTimeInterval(-10 * 86_400), forKey: trialKey)

        let source = StubEntitlementSource([.pro])
        let manager = StoreManager(entitlements: source)
        await manager.configure()
        XCTAssertTrue(isPurchased(manager), "退款前应为 purchased")

        await source.set([])          // 退款后 StoreKit 不再返回这条交易
        await manager.refreshEntitlement()

        XCTAssertFalse(manager.isUnlocked, "退款后必须撤销解锁，实际 \(manager.state)")
        XCTAssertTrue(isExpired(manager), "试用已过期，退款后应落到 expired")
    }

    /// 撤销位被显式置上时，同样不能算已购——即使记录还留在列表里。
    @MainActor
    func testRevokedRecordDoesNotUnlock() async {
        UserDefaults.standard.set(Date().addingTimeInterval(-10 * 86_400), forKey: trialKey)

        let manager = await makeManager(with: [
            EntitlementRecord(productID: StoreManager.productID, isRevoked: true)
        ])

        XCTAssertFalse(isPurchased(manager), "已撤销的交易不该算已购，实际 \(manager.state)")
        XCTAssertFalse(manager.isUnlocked, "试用也过期了，应彻底锁住")
    }

    /// 退款时如果试用期还没过，应退回 trialing，而不是直接锁死。
    @MainActor
    func testRefundDuringTrialReturnsToTrialing() async {
        let source = StubEntitlementSource([.pro])
        let manager = StoreManager(entitlements: source)
        UserDefaults.standard.set(Date(), forKey: trialKey)
        await manager.configure()

        await source.set([])
        await manager.refreshEntitlement()

        XCTAssertTrue(isTrialing(manager), "试用期内退款应回到 trialing，实际 \(manager.state)")
        XCTAssertTrue(manager.isUnlocked, "试用还没结束，仍应放行")
    }

    // MARK: - 1.0 遗留

    /// 1.0 那批用户装的是没有可用 IAP 的版本，App Store 侧查不到交易，
    /// 只认本地标记。这条防的是「1.1 上线把老用户锁在门外」。
    @MainActor
    func testLegacyUnlockFlagStillUnlocks() async {
        UserDefaults.standard.set(true, forKey: legacyUnlockKey)
        UserDefaults.standard.set(Date().addingTimeInterval(-30 * 86_400), forKey: trialKey)

        let manager = await makeManager(with: [])

        XCTAssertTrue(isPurchased(manager), "1.0 遗留标记应继续解锁，实际 \(manager.state)")
    }

    // MARK: - Helpers

    @MainActor
    private func makeManager(with records: [EntitlementRecord]) async -> StoreManager {
        let manager = StoreManager(entitlements: StubEntitlementSource(records))
        await manager.configure()
        return manager
    }

    @MainActor
    private func makeManager() async -> StoreManager {
        await makeManager(with: [])
    }

    @MainActor
    private func isFree(_ m: StoreManager) -> Bool {
        if case .free = m.state { return true }
        return false
    }

    @MainActor
    private func isTrialing(_ m: StoreManager) -> Bool {
        if case .trialing = m.state { return true }
        return false
    }

    @MainActor
    private func isExpired(_ m: StoreManager) -> Bool {
        if case .expired = m.state { return true }
        return false
    }

    @MainActor
    private func isPurchased(_ m: StoreManager) -> Bool {
        if case .purchased = m.state { return true }
        return false
    }

    private func resetLocalState() {
        let d = UserDefaults.standard
        d.removeObject(forKey: trialKey)
        d.removeObject(forKey: legacyUnlockKey)
    }
}

// MARK: - 测试用的交易源

/// 可以中途改返回值的交易源，用来模拟「退款那一刻」。
///
/// 用 actor 而不是 `class + NSLock`：Swift 6 里 `NSLock.lock()` 标了 noasync，
/// 在 async 方法里直接调不过编译。actor 天然 Sendable，也不需要 @unchecked。
private actor StubEntitlementSource: EntitlementSource {
    private var records: [EntitlementRecord]

    init(_ records: [EntitlementRecord] = []) {
        self.records = records
    }

    func currentEntitlements() async -> [EntitlementRecord] {
        records
    }

    func set(_ newRecords: [EntitlementRecord]) {
        records = newRecords
    }
}

private extension EntitlementRecord {
    static var pro: EntitlementRecord {
        EntitlementRecord(productID: "com.rocktier.deeplog.pro")
    }
}
