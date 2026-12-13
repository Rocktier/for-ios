import XCTest
import LongownData

private struct FixedSource: EntitlementSource {
    let records: [EntitlementRecord]
    func currentEntitlements() async -> [EntitlementRecord] { records }
}

@MainActor
final class StoreKitEntitlementTests: XCTestCase {
    func testValidEntitlementUnlocks() async {
        let manager = StoreManager(entitlements: FixedSource(records: [
            EntitlementRecord(productID: StoreManager.productID)
        ]))
        await manager.refreshEntitlement()
        XCTAssertTrue(manager.isUnlocked)
        XCTAssertEqual(manager.state, .purchased)
    }

    func testRevokedEntitlementDoesNotUnlock() async {
        let manager = StoreManager(entitlements: FixedSource(records: [
            EntitlementRecord(productID: StoreManager.productID, isRevoked: true)
        ]))
        await manager.refreshEntitlement()
        XCTAssertFalse(manager.isUnlocked)
        XCTAssertEqual(manager.state, .free)
    }

    func testOtherProductDoesNotUnlock() async {
        let manager = StoreManager(entitlements: FixedSource(records: [
            EntitlementRecord(productID: "com.rocktier.other.pro")
        ]))
        await manager.refreshEntitlement()
        XCTAssertEqual(manager.state, .free)
    }

    func testHardTimeoutReturnsPromptly() async {
        let value = await withHardTimeout(seconds: 1, fallback: -1) { 42 }
        XCTAssertEqual(value, 42)
    }
}
