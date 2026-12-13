// 零依赖测试基元（DataTests 与 CoreTests 同构）。
import Foundation

let g_failures = NSLock()
nonisolated(unsafe) var g_failed = 0
nonisolated(unsafe) var g_passed = 0

func check(_ name: String, _ condition: @autoclosure () -> Bool) {
    if condition() {
        g_passed += 1
        print("  ✓ \(name)")
    } else {
        g_failures.lock(); g_failed += 1; g_failures.unlock()
        print("  ✗ FAIL: \(name)")
    }
}

func checkEqual<T: Equatable>(_ name: String, _ actual: T, _ expected: T) {
    check(name, actual == expected)
}

@MainActor
func reportAndExit(_ suite: String) -> Never {
    print("")
    print("[\(suite)] \(g_passed) passed / \(g_failed) failed")
    exit(g_failed == 0 ? 0 : 1)
}
