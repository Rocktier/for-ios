// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "All2MDCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "All2MDCore", targets: ["All2MDCore"]),
    ],
    targets: [
        .target(name: "All2MDCore"),
        .executableTarget(
            name: "CoreTests",
            dependencies: ["All2MDCore"],
            path: "Tests/CoreTests"
        ),
    ]
)
