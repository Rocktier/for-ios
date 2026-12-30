// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogData",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "DeeplogData", targets: ["DeeplogData"]),
    ],
    dependencies: [
        .package(path: "../DeeplogCore"),
    ],
    targets: [
        .target(
            name: "DeeplogData",
            dependencies: [.product(name: "DeeplogCore", package: "DeeplogCore")]
        ),
        // Pure-Swift test runner (no XCTest dependency) so tests run under
        // Command Line Tools without full Xcode. Uses swift run DataTests.
        .executableTarget(
            name: "DataTests",
            dependencies: ["DeeplogData"],
            path: "Tests/DataTests"
        ),
    ]
)
