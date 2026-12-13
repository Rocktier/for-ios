import Foundation
import XCTest

/// 扩展的 entitlements 必须与 App 对齐。
///
/// 为什么值得一条闸门：交互式 Widget 与控制中心的 intent 在**扩展进程**里执行，
/// 它要靠 App Group 找到同一个 store、靠 iCloud/CloudKit 用同一套 CloudKit 配置打开。
/// 少了任何一项都不会报错——只会表现为「桌面点了 Start，App 里根本没有这次会话」，
/// 或者扩展悄悄降级成本地库。这类失败在界面和日志上都不明显，只能在静态资源上卡住。
///
/// 读的是仓库里的 entitlements 文件（`#filePath` 相对定位），因为 xcodegen 生成工程时
/// 用的就是它，`codesign` 最后签进去的也是它。
final class WidgetEntitlementsTests: XCTestCase {

    private var repoRoot: URL {
        // Sources/DeeplogTests/<本文件> → 上三级。
        // `#filePath` 在 Xcode 里是绝对路径；万一将来换了相对路径的构建方式，
        // 退回「相对当前工作目录」也能定位，不至于整条闸门失效。
        let file = #filePath
        let url = file.hasPrefix("/")
            ? URL(fileURLWithPath: file)
            : URL(fileURLWithPath: file, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
        return url
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func entitlements(_ relativePath: String) throws -> [String: Any] {
        let url = repoRoot.appending(path: relativePath)
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(plist as? [String: Any], "\(relativePath) 不是字典")
    }

    private func appEntitlements() throws -> [String: Any] {
        try entitlements("Sources/DeeplogApp/DeeplogApp.entitlements")
    }

    private func widgetEntitlements() throws -> [String: Any] {
        try entitlements("Sources/DeeplogWidget/DeeplogWidget.entitlements")
    }

    func testWidgetDeclaresSameAppGroupAsApp() throws {
        let app = try XCTUnwrap(
            try appEntitlements()["com.apple.security.application-groups"] as? [String]
        )
        let widget = try XCTUnwrap(
            try widgetEntitlements()["com.apple.security.application-groups"] as? [String],
            "扩展没声明 App Group：intent 会开一个 App 看不见的空库"
        )
        XCTAssertTrue(
            widget.contains("group.com.rocktier.deeplog"),
            "扩展的 App Group 不对：\(widget)"
        )
        XCTAssertEqual(
            Set(widget), Set(app),
            "扩展与 App 的 App Group 不一致——两边会各开一个库"
        )
    }

    func testWidgetDeclaresCloudKitOnSameContainer() throws {
        let widget = try widgetEntitlements()

        let services = try XCTUnwrap(
            widget["com.apple.developer.icloud-services"] as? [String],
            "扩展没开 iCloud 服务：ModelConfiguration 的 .automatic 会静默降级成本地库"
        )
        XCTAssertTrue(services.contains("CloudKit"), "扩展的 iCloud 服务里没有 CloudKit：\(services)")

        let containers = try XCTUnwrap(
            widget["com.apple.developer.icloud-container-identifiers"] as? [String],
            "扩展没声明 iCloud 容器"
        )
        XCTAssertTrue(
            containers.contains("iCloud.com.rocktier.deeplog"),
            "扩展的 iCloud 容器不对：\(containers)"
        )

        // 同一个 SwiftData 库被两种 CloudKit 配置打开是要出事的，
        // 所以扩展必须用 App 那个容器，而不是自己的。
        let appContainers = try XCTUnwrap(
            try appEntitlements()["com.apple.developer.icloud-container-identifiers"] as? [String]
        )
        XCTAssertEqual(
            Set(containers), Set(appContainers),
            "扩展与 App 的 iCloud 容器不一致"
        )
    }
}
