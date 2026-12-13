import Foundation

/// Runtime gate for continuous ambient animation. XCUITest waits for an idle
/// app; a `repeatForever` animation never idles and eats the test budget.
public enum AmbientMotion {
    public static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains { argument in
            guard argument.hasPrefix("-uiTest") else { return false }
            let rest = argument.dropFirst("-uiTest".count)
            return rest.isEmpty || rest.first!.isUppercase
        }
    }

    /// True when ambient loops may run at all.
    public static var allowsAmbientLoop: Bool {
        !isUITesting
    }
}
