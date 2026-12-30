import XCTest

/// iPad Pro 13" App Store screenshot walkthrough (`APP_IPAD_PRO_3GEN_129`, 2732x2048 landscape).
/// The pad root is `PadWorkbenchView` (three columns), so `home.recent.*` from the phone
/// walkthrough does not exist here; the sidebar uses `pad.*` instead.
@MainActor
final class All2MDPadScreenshotUITests: XCTestCase {
    private let app = XCUIApplication()

    private var shotsDir: URL {
        let env = ProcessInfo.processInfo.environment
        let base = env["TEST_RUNNER_SCREENSHOTS_DIR"]
            ?? env["SCREENSHOTS_DIR"]
            ?? "/tmp/md4ai-shots"
        return URL(fileURLWithPath: base)
    }

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["TEST_RUNNER_SCREENSHOTS_DIR"] != nil || env["SCREENSHOTS_DIR"] != nil else {
            throw XCTSkip("Set TEST_RUNNER_SCREENSHOTS_DIR to capture App Store screenshots.")
        }
        try? FileManager.default.createDirectory(at: shotsDir, withIntermediateDirectories: true)
        continueAfterFailure = true
    }

    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let url = shotsDir.appendingPathComponent("\(name).png")
        do {
            try png.write(to: url)
        } catch {
            XCTFail("Could not write \(name).png: \(error)")
        }
    }

    private func waitElement(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 15) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            print("=== MISSING \(label) · hierarchy ===")
            print(app.debugDescription)
            XCTFail("\(label) never appeared")
            return false
        }
        return true
    }

    /// Fails the run when the device is not a 13" iPad, so an iPhone fallback can never
    /// quietly upload phone-sized frames into the iPad artifact.
    private func assertPadScreenGeometry() {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let size = Self.pngPixelSize(of: png)
        let pxWide = size?.width ?? 0
        let pxTall = size?.height ?? 0
        print("=== PADSHOT device=\(ProcessInfo.processInfo.environment["SIM_DEVICE_NAME"] ?? "unknown") px=\(pxWide)x\(pxTall) ===")
        XCTAssertTrue(size != nil, "iPad capture screenshot was unreadable")
        // XCUIDevice rotation does not stick on the iPad simulator, and ASC takes 13" frames
        // in either orientation, so only the 13" pixel size is asserted here.
        XCTAssertTrue(max(pxWide, pxTall) >= 2600, "Expected a 13\" iPad (~2752px) but captured \(pxWide)x\(pxTall) px")
    }

    func testCapturePadStoreScreenshots() {
        app.launchArguments = [
            // MDAppModel.bootstrap() only seeds the demo conversion history entry when this is
            // present; without it the sidebar is empty on a fresh simulator.
            "-uiTestSkipOnboarding",
            "-uiTestSeed",
            "-md4ai.appearance", "light",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()
        // Portrait 13" starts with the sidebar collapsed, so the content area is the first thing on screen.
        guard waitElement(app.buttons["pad.sample"], "pad.sample", timeout: 25) else { return }
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.0)
        if !app.buttons["pad.pack"].waitForExistence(timeout: 5) {
            let reveal = app.buttons["Show Sidebar"]
            if reveal.waitForExistence(timeout: 3) {
                reveal.tap()
            }
        }
        guard waitElement(app.buttons["pad.pack"], "pad.pack after rotation") else { return }
        assertPadScreenGeometry()

        if app.buttons["pad.file.0"].waitForExistence(timeout: 5) {
            app.buttons["pad.file.0"].tap()
        } else if app.buttons["pad.sample"].exists {
            app.buttons["pad.sample"].tap()
        } else {
            XCTFail("No seeded file and no sample button in the pad sidebar")
            return
        }

        let auditHeadline = app.staticTexts["audit.headline"]
        guard waitElement(auditHeadline, "audit.headline") else { return }
        Thread.sleep(forTimeInterval: 1.5)
        snap("10-pad-workbench")

        let split = app.buttons["Split"]
        if split.waitForExistence(timeout: 3) {
            split.tap()
            Thread.sleep(forTimeInterval: 1.2)
            snap("10b-pad-split")
            if app.buttons["Rendered"].exists {
                app.buttons["Rendered"].tap()
                Thread.sleep(forTimeInterval: 0.6)
            }
        }

        // Free tier: pad.pack opens the paywall directly; Pro shows the pack sheet with an unlock CTA.
        app.buttons["pad.pack"].tap()
        if app.buttons["pack.unlock"].waitForExistence(timeout: 8) {
            Thread.sleep(forTimeInterval: 1.0)
            snap("11-pad-pack")
            app.buttons["pack.unlock"].tap()
        }
        guard waitElement(app.buttons["paywall.close"], "paywall.close") else { return }
        Thread.sleep(forTimeInterval: 1.2)
        snap("12-pad-paywall")

        let required = ["10-pad-workbench.png", "12-pad-paywall.png"]
        let missing = required.filter {
            !FileManager.default.fileExists(atPath: shotsDir.appendingPathComponent($0).path)
        }
        XCTAssertTrue(missing.isEmpty, "Missing iPad screenshots: \(missing.joined(separator: ", "))")
        for name in required {
            let url = shotsDir.appendingPathComponent(name)
            let dims = Self.pngPixelSize(at: url)
            print("=== PADSHOT \(name) \(dims ?? "unreadable") ===")
        }
    }

    /// IHDR width/height are big-endian UInt32 at byte offsets 16 and 20 of a PNG.
    private static func pngPixelSize(of data: Data) -> (width: Int, height: Int)? {
        guard data.count >= 24 else { return nil }
        let bytes = [UInt8](data.prefix(24))
        let read: (Int) -> Int = { offset in
            (Int(bytes[offset]) << 24) + (Int(bytes[offset + 1]) << 16) + (Int(bytes[offset + 2]) << 8) + Int(bytes[offset + 3])
        }
        return (read(16), read(20))
    }

    private static func pngPixelSize(at url: URL) -> String? {
        guard let data = try? Data(contentsOf: url), let size = pngPixelSize(of: data) else { return nil }
        return "\(size.width)x\(size.height)"
    }
}
