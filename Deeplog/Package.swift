// swift-tools-version: 6.0
import PackageDescription

// Workspace-level manifest. The actual buildable modules are the local packages
// under Packages/. This root manifest exists so editors can open the folder as
// a SwiftPM workspace; verification runs against each sub-package directly.
let package = Package(
    name: "DeeplogWorkspace",
    products: [],
    targets: [],
    dependencies: [
        .package(path: "Packages/DeeplogCore"),
        .package(path: "Packages/DeeplogData"),
        .package(path: "Packages/DeeplogUI"),
    ]
)
