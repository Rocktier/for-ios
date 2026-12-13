// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LongownCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LongownCore", targets: ["LongownCore"]),
    ],
    targets: [
        .target(name: "LongownCore"),
        // Pure-Swift runner: XCTest unavailable under Command Line Tools.
        .executableTarget(
            name: "CoreTests",
            dependencies: ["LongownCore"],
            path: "Tests/CoreTests"
        ),
    ]
)
