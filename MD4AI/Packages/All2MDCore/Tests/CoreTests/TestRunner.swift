import Foundation

// Minimal zero-dependency assertion harness for Command Line Tools.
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

    static func equal<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        if actual == expected {
            passed += 1
            print("  PASS  \(label)")
        } else {
            failures += 1
            print("  FAIL  \(label): got \(actual), expected \(expected)")
        }
    }

    static func finish() -> Never {
        print("---- CoreTests: \(passed) passed, \(failures) failed ----")
        exit(failures == 0 ? 0 : 1)
    }
}
