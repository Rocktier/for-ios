// swift-tools-version: 6.0
import PackageDescription

// Workspace-level manifest. Buildable modules are the local packages under
// Packages/. Verified directly with `swift build/run --package-path`.
let package = Package(
    name: "LongownWorkspace",
    products: [],
    targets: [],
    dependencies: [
        .package(path: "Packages/LongownCore"),
        .package(path: "Packages/LongownData"),
        .package(path: "Packages/LongownUI"),
    ]
)
