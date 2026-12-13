// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RealWuhan",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "RealWuhan", targets: ["RealWuhan"])
    ],
    targets: [
        .target(name: "RealWuhan", path: "Sources/RealWuhan"),
        .testTarget(name: "RealWuhanTests", dependencies: ["RealWuhan"], path: "Tests/RealWuhanTests")
    ]
)