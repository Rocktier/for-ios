// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BoneAndInkData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BoneAndInkData", targets: ["BoneAndInkData"]),
    ],
    dependencies: [
        .package(path: "../BoneAndInkCore"),
    ],
    targets: [
        .target(
            name: "BoneAndInkData",
            dependencies: [.product(name: "BoneAndInkCore", package: "BoneAndInkCore")],
            resources: [
                // 80 字标准数据包（canonical，data/sample-glyphs.json 已并入）。
                .copy("Resources/glyphs.json"),
            ]
        ),
        .executableTarget(
            name: "DataTests",
            dependencies: [
                "BoneAndInkData",
                .product(name: "BoneAndInkCore", package: "BoneAndInkCore"),
            ],
            path: "Tests/DataTests"
        ),
    ]
)
