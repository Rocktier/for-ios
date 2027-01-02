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
        Thread.sleep(forTimeInterval: 0.9)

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

        let redact = app.buttons["reader.redact"]
        guard waitElement(redact, "reader.redact", timeout: 6) else { return }
        mark("S2_START")
        redact.tap()
        guard waitElement(app.staticTexts["toast"], "redaction toast", timeout: 6) else { return }
        Thread.sleep(forTimeInterval: 3.8)

        let copy = app.buttons["reader.copy"]
        guard waitElement(copy, "reader.copy", timeout: 6) else { return }
        mark("S3_START")
        copy.tap()
        guard waitElement(app.staticTexts["toast"], "copied redacted toast", timeout: 5) else { return }
        Thread.sleep(forTimeInterval: 1.9)
        mark("S3_END")

        let unmask = app.buttons["reader.unmask"]
        guard waitElement(unmask, "reader.unmask", timeout: 6) else { return }
        mark("S5_START")
        unmask.tap()
        Thread.sleep(forTimeInterval: 0.8)
        let sample = app.buttons["unmask.sample"]
        guard waitElement(sample, "unmask.sample", timeout: 8) else { return }
        sample.tap()
        let preview = app.staticTexts["unmask.preview"]
        guard waitElement(preview, "unmask.preview", timeout: 8) else { return }
        Thread.sleep(forTimeInterval: 3.4)
        mark("S6_START")

        let unmaskCopy = app.buttons["unmask.copy"]
        guard waitElement(unmaskCopy, "unmask.copy", timeout: 6) else { return }
        unmaskCopy.tap()
        guard waitElement(app.staticTexts["toast"], "copied restored toast", timeout: 5) else { return }
        Thread.sleep(forTimeInterval: 1.9)
        mark("S6_END")

        print("DEMO_MARK_FINAL marks=\(marks.keys.sorted())")
    }
}
