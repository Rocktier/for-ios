import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

@main
struct BoneAndInkApp: App {
    // 80 字离线目录；加载失败时以空目录启动（DataTests 已在 CI 守合同）。
    @State private var glyphs: [Glyph] = (try? GlyphCatalog.load()) ?? []
    // 松烟夜必须活过下一次启动：`@State` 让它每次回宣纸昼，用户选的等于没选。
    @AppStorage("boneandink.theme.id") private var theme: BnInkTheme = .xuanPaper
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
        }
    }
}
