import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

@main
struct BoneAndInkApp: App {
    // 80 字离线目录；加载失败时以空目录启动（DataTests 已在 CI 守合同）。
    @State private var glyphs: [Glyph] = (try? GlyphCatalog.load()) ?? []
    @State private var theme: BnInkTheme = .xuanPaper
    @State private var store = StoreManager()
    @Environment(\.colorScheme) private var systemScheme

    init() {
        BoneFontRegistrar.register()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(glyphs: glyphs, theme: $theme)
                .applyTheme(theme)
                .environment(store)
                .task { await store.configure() }
                .onOpenURL { url in
                    // boneandink://glyph/<id> —— Dispatch 4 接本地通知/Widget 深链
                    guard url.scheme == "boneandink", url.host == "glyph" else { return }
                    // 具体路由由 ContentView 的 selection 状态承接（后续 Dispatch 接通）
                }
        }
    }
}
