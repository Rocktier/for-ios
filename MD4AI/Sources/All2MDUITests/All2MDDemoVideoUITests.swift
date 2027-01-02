import XCTest
import QuartzCore

/// CI-recorded 20s demo video walkthrough (single Pro session, no app.terminate()).
/// Guarded by TEST_RUNNER_RECORD_DEMO=1 so regular test runs skip it.
/// Marks are wall-clock epoch seconds written to /tmp/demo_marks.json; the
/// compose script trims the simulator recording against those marks.
@MainActor
final class All2MDDemoVideoUITests: XCTestCase {
    private let app = XCUIApplication()
    private var marks: [String: Double] = [:]

    private var isRecordingEnabled: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["RECORD_DEMO"] == "1" || env["TEST_RUNNER_RECORD_DEMO"] == "1"
    }

    private var marksPath: String {
        let env = ProcessInfo.processInfo.environment
        return env["DEMO_MARKS_PATH"]
            ?? env["TEST_RUNNER_DEMO_MARKS_PATH"]
            ?? "/tmp/demo_marks.json"
    }

    override func setUpWithError() throws {
        guard isRecordingEnabled else {
            throw XCTSkip("Set TEST_RUNNER_RECORD_DEMO=1 to record the demo video.")
        }
        continueAfterFailure = false
    }

    private func mark(_ name: String) {
        let ts = Date().timeIntervalSince1970
        marks[name] = ts
        print("DEMO_MARK=\(name) ts=\(ts) uptime=\(CACurrentMediaTime())")
        if let data = try? JSONSerialization.data(withJSONObject: marks, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: marksPath))
        }
    }

    private func waitElement(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 12) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            print("=== MISSING \(label) · hierarchy ===")
            print(app.debugDescription)
            XCTFail("\(label) never appeared")
            return false
        }
        return true
    }

    func testRecordDemoVideo() {
        app.launchArguments = [
            "-uiTestSkipOnboarding",
            "-uiTestSeed",
            "-uiTestUnlockPro",
            "-md4ai.appearance", "light",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()

        let brand = app.staticTexts["home.brand"]
        guard waitElement(brand, "home.brand", timeout: 25) else { return }
        mark("S1_HOME")
        Thread.sleep(forTimeInterval: 1.5)

        let demo = app.buttons["home.demoContract"]
        guard waitElement(demo, "home.demoContract", timeout: 10) else { return }
        for _ in 0..<4 where !(demo.exists && demo.isHittable) {
            app.swipeUp()
            _ = demo.waitForExistence(timeout: 1)
        }
        demo.tap()

        let readerAudit = app.buttons["reader.audit"]
        guard waitElement(readerAudit, "reader.audit", timeout: 15) else { return }
        mark("S1_READ")
        Thread.sleep(forTimeInterval: 2.4)

        // First redact tap runs the on-device NER scan synchronously on the main
        // thread, so tap() only returns once the placeholders are rendered.
        // Marks after tap() anchor clips on settled visuals, not on the tap start.
        let redact = app.buttons["reader.redact"]
        guard waitElement(redact, "reader.redact", timeout: 6) else { return }
        redact.tap()
        mark("S2_SHOWN")
        Thread.sleep(forTimeInterval: 4.0)

        let copy = app.buttons["reader.copy"]
        guard waitElement(copy, "reader.copy", timeout: 6) else { return }
        copy.tap()
        mark("S3_SHOWN")
        Thread.sleep(forTimeInterval: 2.0)

        let unmask = app.buttons["reader.unmask"]
        guard waitElement(unmask, "reader.unmask", timeout: 6) else { return }
        unmask.tap()
        mark("S5_SHEET")
        Thread.sleep(forTimeInterval: 0.9)

        let sample = app.buttons["unmask.sample"]
        if !sample.exists {
            guard waitElement(sample, "unmask.sample", timeout: 8) else { return }
        }
        sample.tap()
        mark("S5_RESTORED")
        let preview = app.staticTexts["unmask.preview"]
        guard waitElement(preview, "unmask.preview", timeout: 8) else { return }
        Thread.sleep(forTimeInterval: 3.0)

        let unmaskCopy = app.buttons["unmask.copy"]
        guard waitElement(unmaskCopy, "unmask.copy", timeout: 6) else { return }
        mark("S6_START")
        // Coordinate tap skips the element hit-point/interruption query that
        // stalled ~13s on this sheet button in CI, so the copy toast lands
        // right after S6_START and stays inside the 2.0s clip.
        unmaskCopy.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1.2)
        guard !preview.exists else {
            XCTFail("unmask sheet did not dismiss after copying restored reply")
            return
        }
        mark("S6_END")
        Thread.sleep(forTimeInterval: 0.4)

        print("DEMO_MARK_FINAL marks=\(marks.keys.sorted())")
    }
}
