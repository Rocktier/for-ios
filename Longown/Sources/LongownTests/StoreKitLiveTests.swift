import XCTest

/// Sandbox purchase itself must be verified on a real device. What CI can
/// verify is that the StoreKit 2 configuration actually ships in the test
/// bundle — without it SKTestSession(configurationFileNamed:) silently fails.
final class StoreKitLiveTests: XCTestCase {
    func testStoreKitConfigurationIsBundled() {
        let bundle = Bundle(for: Self.self)
        XCTAssertNotNil(
            bundle.url(forResource: "Configuration", withExtension: "storekit"),
            "Configuration.storekit must be a test target resource"
        )
    }
}
