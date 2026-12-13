// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LongownData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LongownData", targets: ["LongownData"]),
    ],
    dependencies: [
        .package(path: "../LongownCore"),
    ],
    targets: [
        .target(
            name: "LongownData",
            dependencies: [.product(name: "LongownCore", package: "LongownCore")]
        ),
        .executableTarget(
            name: "DataTests",
            dependencies: ["LongownData"],
            path: "Tests/DataTests"
        ),
    ]
)
