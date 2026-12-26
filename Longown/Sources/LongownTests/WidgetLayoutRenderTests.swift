import XCTest
import SwiftUI
import UIKit
import LongownCore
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

    func testLockScreenWidgetRenders() {
        let renderer = ImageRenderer(content: WidgetLockView(snapshot: snapshot).frame(width: 320, height: 80))
        XCTAssertNotNil(renderer.cgImage)
    }

    /// Medium widget must fit both systemMedium heights without clipping; the
    /// per-use row carries a 44pt +1 target while the per-day row hides it.
    func testMediumWidgetFitsWithoutClipping() {
        let mediumSnapshot = WidgetSnapshot(
            activeCount: 2,
            dailyBurn: 3.25,
            totalHeld: 1500,
            currencyCode: "USD",
            topItems: [
                WidgetItemSnapshot(
                    id: UUID(), name: "Camera Lens", dailyCost: 2.5, daysHeld: 120,
                    trackingMode: TrackingMode.perUse.rawValue
                ),
                WidgetItemSnapshot(
                    id: UUID(), name: "Wool Coat", dailyCost: 0.75, daysHeld: 800,
                    trackingMode: TrackingMode.perDay.rawValue
                ),
            ]
        )
        let view = MediumUseWidgetView(snapshot: mediumSnapshot) { _ in
            Image(systemName: "plus.circle")
                .font(.caption.weight(.semibold))
                .frame(width: 44, height: 44)
        }
        for size in [CGSize(width: 329, height: 155), CGSize(width: 291, height: 141)] {
            let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
            renderer.scale = 1
            let image = renderer.cgImage
            XCTAssertNotNil(image, "Medium widget failed to render at \(size)")
            XCTAssertGreaterThanOrEqual(image?.width ?? 0, Int(size.width))
            XCTAssertGreaterThanOrEqual(image?.height ?? 0, Int(size.height))

            let host = UIHostingController(rootView: view.fixedSize(horizontal: false, vertical: true))
            let fitting = host.sizeThatFits(in: CGSize(width: size.width, height: .greatestFiniteMagnitude))
            XCTAssertLessThanOrEqual(
                ceil(fitting.height),
                size.height,
                "Medium widget content overflows \(size.height)pt at \(size.width)pt width"
            )
        }
    }
}
