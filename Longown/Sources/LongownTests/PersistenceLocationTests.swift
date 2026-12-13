import XCTest
import LongownData

final class PersistenceLocationTests: XCTestCase {
    func testAppGroupIdentifier() {
        XCTAssertEqual(LongownAppGroup.id, "group.com.rocktier.longown")
    }

    func testSnapshotRoundTripAfterAddingCurrency() throws {
        let snapshot = WidgetSnapshot(
            activeCount: 1,
            dailyBurn: 2.5,
            totalHeld: 500,
            currencyCode: "JPY",
            topItems: [WidgetItemSnapshot(
                id: UUID(), name: "Camera", dailyCost: 2.5, daysHeld: 200
            )]
        )
        let decoded = try JSONDecoder().decode(
            WidgetSnapshot.self,
            from: JSONEncoder().encode(snapshot)
        )
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.currencyCode, "JPY")
    }
}
