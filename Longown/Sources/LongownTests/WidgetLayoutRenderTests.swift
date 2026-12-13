import XCTest
import SwiftUI
import LongownData
import LongownUI

@MainActor
final class WidgetLayoutRenderTests: XCTestCase {
    private var snapshot: WidgetSnapshot {
        WidgetSnapshot(
            activeCount: 2,
            dailyBurn: 3.25,
            totalHeld: 1500,
            currencyCode: "USD",
            topItems: [
                WidgetItemSnapshot(id: UUID(), name: "Laptop", dailyCost: 3, daysHeld: 400),
                WidgetItemSnapshot(id: UUID(), name: "Coat", dailyCost: 0.25, daysHeld: 800),
            ]
        )
    }

    func testSmallWidgetRenders() {
        let renderer = ImageRenderer(content: WidgetSmallView(snapshot: snapshot).frame(width: 160, height: 160))
        XCTAssertNotNil(renderer.cgImage)
    }

    func testMediumWidgetRenders() {
        let renderer = ImageRenderer(content: WidgetMediumView(snapshot: snapshot).frame(width: 320, height: 160))
        XCTAssertNotNil(renderer.cgImage)
    }

    func testLockScreenWidgetRenders() {
        let renderer = ImageRenderer(content: WidgetLockView(snapshot: snapshot).frame(width: 320, height: 80))
        XCTAssertNotNil(renderer.cgImage)
    }
}
