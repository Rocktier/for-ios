// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogCore",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "DeeplogCore", targets: ["DeeplogCore"]),
    ],
    targets: [
        .target(name: "DeeplogCore"),
        // Pure-Swift test runner (no XCTest dependency) so tests run under
        // Command Line Tools without full Xcode. Uses swift run TestCore.
        .executableTarget(
            name: "CoreTests",
            dependencies: ["DeeplogCore"],
            path: "Tests/CoreTests"
        ),
    ]
)
