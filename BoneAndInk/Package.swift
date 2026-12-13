// swift-tools-version: 6.0
import PackageDescription

// Workspace-level manifest. The buildable modules are the local packages
// under Packages/. Verification runs against each sub-package directly.
let package = Package(
    name: "BoneAndInkWorkspace",
    products: [],
    dependencies: [
        .package(path: "Packages/BoneAndInkCore"),
        .package(path: "Packages/BoneAndInkData"),
        .package(path: "Packages/BoneAndInkUI"),
    ],
    targets: []
)
