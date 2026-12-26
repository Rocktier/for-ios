// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "All2MDUI",
    // macOS 14 lets SwiftUI sources type-check locally under Command Line Tools.
    // Shipping target stays iOS 17+.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "All2MDUI", targets: ["All2MDUI"]),
    ],
    dependencies: [
        .package(path: "../All2MDCore"),
        .package(path: "../All2MDData"),
    ],
    targets: [
        .target(
            name: "All2MDUI",
            dependencies: [
                .product(name: "All2MDCore", package: "All2MDCore"),
                .product(name: "All2MDData", package: "All2MDData"),
            ]
        ),
    ]
)
