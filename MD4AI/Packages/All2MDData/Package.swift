// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "All2MDData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "All2MDData", targets: ["All2MDData"]),
    ],
    dependencies: [
        .package(path: "../All2MDCore"),
    ],
    targets: [
        .target(
            name: "All2MDData",
            dependencies: [.product(name: "All2MDCore", package: "All2MDCore")]
        ),
        .executableTarget(
            name: "DataTests",
            dependencies: ["All2MDData"],
            path: "Tests/DataTests"
        ),
    ]
)
