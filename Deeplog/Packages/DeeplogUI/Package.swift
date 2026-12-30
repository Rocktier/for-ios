// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogUI",
    // macOS 14 is declared so the UI sources can be syntax/type-checked locally
    // with `swift build` under Command Line Tools. The shipping target is iOS 17+.
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "DeeplogUI", targets: ["DeeplogUI"]),
    ],
    dependencies: [
        .package(path: "../DeeplogCore"),
    ],
    targets: [
        .target(
            name: "DeeplogUI",
            dependencies: [.product(name: "DeeplogCore", package: "DeeplogCore")]
        ),
    ]
)
