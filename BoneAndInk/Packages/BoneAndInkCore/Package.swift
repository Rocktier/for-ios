// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BoneAndInkCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BoneAndInkCore", targets: ["BoneAndInkCore"]),
    ],
    targets: [
        .target(name: "BoneAndInkCore"),
        // Pure-Swift test runner (no XCTest dependency) so tests run under
        // Command Line Tools without full Xcode. Uses swift run CoreTests.
        .executableTarget(
            name: "CoreTests",
            dependencies: ["BoneAndInkCore"],
            path: "Tests/CoreTests"
        ),
    ]
)
