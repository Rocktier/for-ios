// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LongownUI",
    // macOS 14 lets SwiftUI sources type-check locally under Command Line Tools.
    // Shipping target stays iOS 17+.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LongownUI", targets: ["LongownUI"]),
    ],
    dependencies: [
        .package(path: "../LongownCore"),
        .package(path: "../LongownData"),
    ],
    targets: [
        .target(
            name: "LongownUI",
            dependencies: [
                .product(name: "LongownCore", package: "LongownCore"),
                .product(name: "LongownData", package: "LongownData"),
            ]
        ),
    ]
)
