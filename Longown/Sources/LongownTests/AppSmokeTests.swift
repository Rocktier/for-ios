import XCTest

/// Phase 0 smoke target. Phase 1 logic is covered by the pure-Swift runners;
/// Phase 2 replaces this with StoreKit entitlement tests.
final class AppSmokeTests: XCTestCase {
    func testSmoke() {
        XCTAssertEqual(1 + 1, 2)
    }
}
