import XCTest
import UIKit

/// CI screenshot walkthrough. All navigation uses accessibilityIdentifier so the
/// same flow works in every locale (including ar RTL). Screenshots are written to
/// TEST_RUNNER_SCREENSHOTS_DIR (set by ci.yml), falling back to /tmp/longown-shots.
@MainActor
final class LongownScreenshotUITests: XCTestCase {
    private let app = XCUIApplication()

    private var shotsDir: URL {
        let env = ProcessInfo.processInfo.environment
        let base = env["TEST_RUNNER_SCREENSHOTS_DIR"]
            ?? env["SCREENSHOTS_DIR"]
            ?? "/tmp/longown-shots"
        return URL(fileURLWithPath: base)
    }

    private var language: String {
        let env = ProcessInfo.processInfo.environment
        return env["TEST_RUNNER_SCREENSHOT_LANGUAGE"]
            ?? env["SCREENSHOT_LANGUAGE"]
            ?? ""
    }

    override func setUpWithError() throws {
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    @discardableResult
    private func snap(_ name: String) -> Data {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let prefix = language.isEmpty ? "" : language + "-"
        try? png.write(to: shotsDir.appendingPathComponent("\(prefix)\(name).png"))
        return png
    }

    private func waitElement(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        guard element.waitForExistence(timeout: timeout) else { return false }
        if element.isHittable { return true }
        let deadline = Date().addingTimeInterval(min(3, timeout))
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
            if element.isHittable { return true }
        }
        return element.isHittable
    }

    private func dismissSystemAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for candidate in [app, springboard] where candidate.alerts.firstMatch.exists {
            let buttons = candidate.alerts.firstMatch.buttons
            if buttons.count > 0 {
                buttons.element(boundBy: buttons.count - 1).tap()
            }
        }
    }

    private func tab(_ id: String, index: Int) -> XCUIElement {
        // iPadOS 26 renders SwiftUI TabView as a floating top bar where each tab
        // item exposes nested Button descendants sharing the same identifier.
        // `.firstMatch` avoids ambiguous-match failures on `isHittable` / `tap()`.
        let byID = app.buttons.matching(identifier: id).firstMatch
        if byID.exists { return byID }
        let barButton = app.tabBars.buttons.element(boundBy: index)
        if barButton.exists { return barButton }
        return UIDevice.current.userInterfaceIdiom == .pad ? byID : barButton
    }

    func testCaptureAllScreens() throws {
        let locale = language.isEmpty ? "en" : language
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        app.launchArguments = [
            "-uiTestSeed",
            "-uiTestSkipOnboarding",
            "-AppleLanguages", "(\(locale))",
            "-AppleLocale", locale == "en" ? "en_US" : locale,
        ]
        app.launch()
        dismissSystemAlerts()

        if UIDevice.current.userInterfaceIdiom == .pad {
            // A 13-inch iPad in landscape captures at 2752×2064 points×scale.
            // A narrow/portrait frame means the run drifted to an iPhone simulator
            // or failed to rotate; both make the split-view walk invalid.
            Thread.sleep(forTimeInterval: 1)
            let image = XCUIScreen.main.screenshot().image
            let pixelWidth = image.size.width * image.scale
            let pixelHeight = image.size.height * image.scale
            print("IPAD SCREENSHOT PIXELS \(Int(pixelWidth))x\(Int(pixelHeight))")
            XCTAssertGreaterThanOrEqual(pixelWidth, 2600, "iPad screenshot must be landscape 13-inch width ≥2600px, got \(pixelWidth)x\(pixelHeight)")
            XCTAssertGreaterThan(pixelWidth, pixelHeight, "iPad screenshot must be landscape, got \(pixelWidth)x\(pixelHeight)")
        }

        guard waitElement(tab("tab.items", index: 0)) else {
            print("=== ITEMS MISSING · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Items tab never appeared")
            return
        }
        Thread.sleep(forTimeInterval: 1)
        snap("01-items")

        // Add sheet
        app.buttons.matching(identifier: "items.add").firstMatch.tap()
        let addName = app.textFields.matching(identifier: "add.name").firstMatch
        guard waitElement(addName) else {
            XCTFail("Add sheet did not open")
            return
        }
        snap("02-add-sheet")
        app.buttons["Cancel"].firstMatch.tap()
        _ = addName.waitForNonExistence(timeout: 5)

        // Item detail → share templates
        guard let row = app.buttons.allElementsBoundByIndex.first(where: { $0.identifier.hasPrefix("item.row.") }),
              waitElement(row) else {
            XCTFail("Seeded item row missing")
            return
        }
        row.tap()
        let detailShare = app.buttons.matching(identifier: "detail.share").firstMatch
        guard detailShare.waitForExistence(timeout: 10) else {
            XCTFail("Detail share entry missing")
            return
        }
        Thread.sleep(forTimeInterval: 1)
        snap("03-item-detail")

        // 详情页高度会随 Hero/衰减卡变化，一次 swipe 未必到底；盲点不可见坐标会静默落空。
        for _ in 0..<4 where !detailShare.isHittable {
            app.swipeUp()
            _ = detailShare.waitForExistence(timeout: 1)
        }
        guard detailShare.isHittable else {
            print("=== DETAIL SHARE NOT HITTABLE · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Detail share entry not hittable")
            return
        }
        detailShare.tap()
        let save = app.buttons.matching(identifier: "share.save").firstMatch
        var opened = save.waitForExistence(timeout: 8)
        if !opened {
            snap("04-share-missing")
            print("=== SHARE SHEET NOT OPENED AFTER TAP · hierarchy ===")
            print(app.debugDescription)
            if detailShare.isHittable { detailShare.tap() }
            opened = save.waitForExistence(timeout: 10)
        }
        guard opened else {
            XCTFail("Share studio missing")
            return
        }
        Thread.sleep(forTimeInterval: 1)
        snap("04-share-single")

        let hidePrice = app.switches.matching(identifier: "share.hidePrice").firstMatch
        if hidePrice.exists && !hidePrice.isHittable {
            app.swipeUp()
        }
        if hidePrice.exists {
            hidePrice.tap()
        }
        Thread.sleep(forTimeInterval: 0.5)
        snap("05-share-private")

        let format = app.segmentedControls.matching(identifier: "share.format").firstMatch
        if format.exists {
            if !format.isHittable { app.swipeUp() }
            format.buttons.element(boundBy: 1).tap()
        }
        Thread.sleep(forTimeInterval: 0.5)
        snap("06-share-tall")

        app.buttons.matching(identifier: "share.close").firstMatch.tap()
        // The simulator can stall for several seconds under load before the pop
        // transition finishes; wait on the live query rather than a cached element.
        if !app.buttons.matching(identifier: "share.save").firstMatch.waitForNonExistence(timeout: 15) {
            snap("07-share-stuck")
            print("=== SHARE SHEET DID NOT DISMISS · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Share sheet did not dismiss")
            return
        }

        // 关闭分享后回到 Push 详情页，通过原生导航返回按钮回到列表。
        // iPad 分栏下详情常驻右侧、无返回按钮（首个导航按钮是侧栏开关，误点会收起列表）。
        if UIDevice.current.userInterfaceIdiom != .pad {
            let backButton = app.navigationBars.buttons.element(boundBy: 0)
            if backButton.waitForExistence(timeout: 5) && backButton.isHittable {
                backButton.tap()
            } else {
                app.swipeRight()
            }
        }

        // Archived segment
        let filter = app.segmentedControls.matching(identifier: "items.filter").firstMatch
        if UIDevice.current.userInterfaceIdiom == .pad && !filter.exists {
            let showSidebar = app.buttons["Show Sidebar"].firstMatch
            if showSidebar.exists && showSidebar.isHittable {
                showSidebar.tap()
            }
        }
        guard waitElement(filter, timeout: 5) else {
            snap("07-filter-missing")
            print("=== ITEMS FILTER NOT VISIBLE · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Items list not reachable after closing sheets")
            return
        }
        filter.buttons.element(boundBy: 1).tap()
        Thread.sleep(forTimeInterval: 0.5)
        snap("07-archived")
        filter.buttons.element(boundBy: 0).tap()

        let insightsTab = tab("tab.insights", index: 1)
        guard waitElement(insightsTab, timeout: 5) else {
            snap("08-insights-tab-missing")
            print("=== INSIGHTS TAB MISSING · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Insights tab missing")
            return
        }
        insightsTab.tap()
        Thread.sleep(forTimeInterval: 0.8)
        snap("08-insights")

        let settingsTab = tab("tab.settings", index: 2)
        guard waitElement(settingsTab, timeout: 5) else {
            snap("09-settings-tab-missing")
            print("=== SETTINGS TAB MISSING · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Settings tab missing")
            return
        }
        settingsTab.tap()
        Thread.sleep(forTimeInterval: 0.8)
        snap("09-settings")

        let proButton = app.buttons.matching(identifier: "settings.pro").firstMatch
        _ = proButton.waitForExistence(timeout: 3)
        for _ in 0..<3 where !(proButton.exists && proButton.isHittable) {
            app.swipeUp()
            _ = proButton.waitForExistence(timeout: 1)
        }
        guard proButton.waitForExistence(timeout: 5) && proButton.isHittable else {
            snap("09-settings-no-pro")
            print("=== SETTINGS.PRO MISSING · hierarchy ===")
            print(app.debugDescription)
            XCTFail("Pro entry missing in settings")
            return
        }
        proButton.tap()
        if waitElement(app.buttons.matching(identifier: "paywall.buy").firstMatch) {
            Thread.sleep(forTimeInterval: 0.5)
            snap("10-paywall")
        }
    }
}
