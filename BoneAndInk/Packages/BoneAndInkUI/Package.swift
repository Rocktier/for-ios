// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BoneAndInkUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BoneAndInkUI", targets: ["BoneAndInkUI"]),
    ],
    dependencies: [
        .package(path: "../BoneAndInkCore"),
    ],
    targets: [
        .target(
            name: "BoneAndInkUI",
            dependencies: [.product(name: "BoneAndInkCore", package: "BoneAndInkCore")]
        )
    ]
)
