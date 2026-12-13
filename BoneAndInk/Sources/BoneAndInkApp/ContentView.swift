import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

struct ContentView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @State private var tab = 0
    @State private var selectedGlyph: Glyph?
    @State private var showingPaywall = false

    private var freeGlyphs: [Glyph] { glyphs.filter(\.free) }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                GlyphHomeView(
                    glyphs: glyphs,
                    dailyGlyph: GlyphAggregation.dailyGlyph(in: freeGlyphs, on: Date()),
                    selectedGlyph: $selectedGlyph,
                    showingPaywall: $showingPaywall
                )
                .navigationDestination(item: $selectedGlyph) { glyph in
                    GlyphDetailView(glyph: glyph)
                }
            }
            .tabItem { Label("Explore", systemImage: "book.closed") }
            .tag(0)

            NavigationStack {
                ComparisonView(glyphs: glyphs, selectedGlyph: $selectedGlyph)
                    .navigationDestination(item: $selectedGlyph) { glyph in
                        GlyphDetailView(glyph: glyph)
                    }
            }
            .tabItem { Label("Radicals", systemImage: "square.stack.3d.up") }
            .tag(1)

            NavigationStack {
                ShareCardView(glyphs: glyphs, theme: $theme)
            }
            .tabItem { Label("Share", systemImage: "square.and.arrow.up") }
            .tag(2)

            NavigationStack {
                SettingsView(theme: $theme, showingPaywall: $showingPaywall)
            }
            .tabItem { Label("Settings", systemImage: "gearshape") }
            .tag(3)
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
    }
}

/// 轻量设置页：主题切换 + Pro 入口（StoreKit 在 Dispatch 4 接入，本阶段不设本地解锁暗门）。
private struct SettingsView: View {
    @Binding var theme: BnInkTheme
    @Binding var showingPaywall: Bool

    var body: some View {
        List {
            Section("Appearance") {
                Picker("Theme", selection: $theme) {
                    ForEach(BnInkTheme.all) { option in
                        Text(option.name).tag(option)
                    }
                }
                .pickerStyle(.menu)
            }
            Section("Collection") {
                Button("Unlock all 80 characters") { showingPaywall = true }
                    .buttonStyle(PressScaleButtonStyle())
            }
        }
        .navigationTitle("Settings")
    }
}
