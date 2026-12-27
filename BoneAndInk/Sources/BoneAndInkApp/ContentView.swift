import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

/// iOS 26 浮动 Tab Bar 是半透明浮层，不缩 ScrollView 的 content safe area：胶囊顶距屏底约 103pt，
/// 两个 root tab 的最后一行必须自己让开，否则压在胶囊下读不出。
enum BnRootLayout {
    static let tabBarClearance: CGFloat = 116
}

struct ContentView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    private enum RootTab: Hashable { case explore, radicals }
    @State private var tab: RootTab = .explore
    // 两个 Tab 各自持有栈顶选择：共用一个 binding 会让两个 navigationDestination 同时命中，
    // 切 Tab 时另一条栈被自动推出一个详情页。
    @State private var exploreGlyph: Glyph?
    @State private var radicalsGlyph: Glyph?
    @State private var showingPaywall = false
    @State private var showingSettings = false
    @Environment(StoreManager.self) private var store
    private let limits = BnInkPlanLimits()

    private var freeGlyphs: [Glyph] { glyphs.filter(\.free) }
    /// Pro 买断解锁全 80 字 Daily Glyph 轮转；免费层轮转 5 主题均衡 15 字。
    private var dailyPool: [Glyph] { store.isUnlocked ? glyphs : freeGlyphs }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                GlyphHomeView(
                    glyphs: glyphs,
                    dailyGlyph: GlyphAggregation.dailyGlyph(in: dailyPool, on: Date()),
                    selectedGlyph: $exploreGlyph,
                    showingPaywall: $showingPaywall,
                    showingSettings: $showingSettings
                )
                .navigationDestination(item: $exploreGlyph) { glyph in
                    GlyphDetailView(glyph: glyph, glyphs: glyphs, theme: $theme)
                }
                .navigationDestination(for: GlyphCategory.self) { category in
                    CategoryGlyphsView(
                        category: category,
                        glyphs: glyphs,
                        selectedGlyph: $exploreGlyph,
                        showingPaywall: $showingPaywall
                    )
                }
                // 两个 root tab 都不要导航栏：品牌块自己占住顶部，齿轮跟品牌同一行，
                // 免得空栏把设置按钮顶到状态栏边上。
                .toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $showingSettings) {
                    NavigationStack {
                        SettingsView(glyphs: glyphs, theme: $theme)
                            .navigationTitle("Settings")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Done") { showingSettings = false }
                                }
                            }
                    }
                    .applyTheme(theme)
                }
            }
            .tabItem { Label("Explore", systemImage: "book.closed") }
            .tag(RootTab.explore)

            NavigationStack {
                ComparisonView(glyphs: glyphs, selectedGlyph: $radicalsGlyph)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(item: $radicalsGlyph) { glyph in
                        GlyphDetailView(glyph: glyph, glyphs: glyphs, theme: $theme)
                    }
            }
            .tabItem { Label("Radicals", systemImage: "square.stack.3d.up") }
            .tag(RootTab.radicals)
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
        .onOpenURL { url in
            switch GlyphDeepLink.resolve(url, in: glyphs, proUnlocked: store.isUnlocked, limits: limits) {
            case .open(let glyph):
                tab = .explore
                exploreGlyph = glyph
            case .paywall:
                tab = .explore
                showingPaywall = true
            case nil:
                break
            }
        }
    }
}

/// 深链 `boneandink://glyph/<id>` 的入口判定：未知字/错 host 忽略，付费字一律回落买断墙。
enum GlyphDeepLink: Equatable {
    case open(Glyph)
    case paywall

    static func resolve(_ url: URL, in glyphs: [Glyph], proUnlocked: Bool, limits: BnInkPlanLimits = BnInkPlanLimits()) -> GlyphDeepLink? {
        guard url.scheme == "boneandink", url.host == "glyph" else { return nil }
        let id = url.lastPathComponent
        guard let glyph = glyphs.first(where: { $0.id == id }) else { return nil }
        return limits.isUnlocked(glyph: glyph, proUnlocked: proUnlocked) ? .open(glyph) : .paywall
    }
}

/// 设置页（Explore 右上角齿轮呼出）：Pro 入口 + 主题切换；解锁状态只来自 StoreKit 交易，无本地暗门。
private struct SettingsView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(StoreManager.self) private var store
    @State private var showingPaywall = false

    var body: some View {
        List {
            Section {
                Button { showingPaywall = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: store.isUnlocked ? "checkmark.seal.fill" : "lock.open.fill")
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.isUnlocked ? "Pro unlocked" : "Unlock all 80 characters")
                                .font(.headline)
                            Text(unlockSubtitle)
                                .font(.caption)
                                .opacity(0.85)
                        }
                        Spacer()
                        if !store.isUnlocked {
                            Image(systemName: "arrow.right")
                        }
                    }
                    .foregroundStyle(theme.cinnabarButtonForeground)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
                }
                .buttonStyle(PressScaleButtonStyle())
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("About the characters") {
                settingRow(
                    "Chinese characters (汉字)",
                    "The writing system of the Chinese language. One character carries one syllable and one core meaning.")
                settingRow(
                    "Where this app starts",
                    "Oracle bone script — pictures carved on turtle plastron and animal bone around 1200 BCE, the oldest substantial corpus of Chinese writing.")
                settingRow(
                    "Three stages per character",
                    "Oracle bone → the small seal of the Shuowen Jiezi (121 CE) → the standard script (楷书) still written today. The headline character is its simplified form; pinyin gives the reading.")
            }

            Section {
                NavigationLink("About Bone & Ink") { AboutView() }
            } footer: {
                Text("Sources, licenses and policies live on their own page.")
            }

            Section("Appearance") {
                ForEach(BnInkTheme.all) { option in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { theme = option }
                    } label: {
                        HStack(spacing: 12) {
                            ThemeSwatch(theme: option)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(LocalizedStringKey(option.name))
                                    .foregroundStyle(theme.ink)
                                Text(option.appearance == .dark ? "Dark" : "Light")
                                    .font(.caption)
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            Spacer()
                            if theme == option {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(option.cinnabar)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
    }

    private func settingRow(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.medium))
            Text(detail).font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private var unlockSubtitle: LocalizedStringKey {
        if store.isUnlocked { return "All 80 characters · watermark-free export." }
        if let price = store.product?.displayPrice {
            return "One-time purchase · \(price)"
        }
        return "One-time purchase · no subscription"
    }
}

private struct ThemeSwatch: View {
    let theme: BnInkTheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: BnInkRadius.chip).fill(theme.background)
            HStack(spacing: 4) {
                Circle().fill(theme.ink).frame(width: 10, height: 10)
                Circle().fill(theme.cinnabar).frame(width: 8, height: 8)
                Circle().fill(theme.celadon).frame(width: 8, height: 8)
            }
        }
        .frame(width: 44, height: 44)
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip).stroke(theme.hairline, lineWidth: 0.5))
    }
}
