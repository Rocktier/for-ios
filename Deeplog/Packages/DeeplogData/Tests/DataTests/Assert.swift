import Foundation

// Minimal zero-dependency assertion harness. Works under Command Line Tools
// where XCTest is unavailable. Each check prints PASS/FAIL and the runner
// exits non-zero on any failure.

@MainActor
enum TestRunner {
    static var failures = 0
    static var passed = 0

    static func check(_ condition: @autoclosure () -> Bool, _ label: String) {
        if condition() {
            passed += 1
            print("  PASS  \(label)")
        } else {
            failures += 1
            print("  FAIL  \(label)")
        }
    }

    static func almostEqual(_ a: Double, _ b: Double, accuracy: Double = 0.001) -> Bool {
        abs(a - b) <= accuracy
    }

    static func finish() -> Never {
        print("---- DataTests: \(passed) passed, \(failures) failed ----")
        exit(failures == 0 ? 0 : 1)
    }
}
