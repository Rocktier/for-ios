import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

/// Bento 主题卡的落点：该主题全部字的索引页。免费字直达详情，65 个付费字先弹墙——
/// 与首页、测验、深链同一套 `BnInkPlanLimits` 判定，不留第二条入口。
struct CategoryGlyphsView: View {
    let category: GlyphCategory
    let glyphs: [Glyph]
    @Binding var selectedGlyph: Glyph?
    @Binding var showingPaywall: Bool
    @Environment(\.bnInkTheme) private var theme
    @Environment(StoreManager.self) private var store
    private let limits = BnInkPlanLimits()
    static let glyphCardRadius: CGFloat = BnInkRadius.card
    @ScaledMetric(relativeTo: .title3) private var glyphSize: CGFloat = 34
    @ScaledMetric(relativeTo: .body) private var glyphHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var cellMinHeight: CGFloat = 96

    private var members: [Glyph] { glyphs.filter { $0.category == category } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(members.count) characters · \(unlockedCount) unlocked")
                    .font(.footnote)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(theme.inkSecondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                    ForEach(members, id: \.id) { glyph in
                        cell(glyph)
                    }
                }
            }
            .padding(20)
        }
        .background {
            ZStack {
                theme.background.ignoresSafeArea()
                BnInkPaperGrain()
            }
        }
        .navigationTitle(LocalizedStringKey(category.displayName))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func cell(_ glyph: Glyph) -> some View {
        let unlocked = limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked)
        return Button {
            if unlocked {
                selectedGlyph = glyph
            } else {
                showingPaywall = true
            }
        } label: {
            VStack(spacing: 5) {
                Text(glyph.hanzi)
                    .font(.system(size: glyphSize, weight: .light, design: .serif))
                    .foregroundStyle(unlocked ? theme.ink : theme.inkSecondary)
                    .frame(height: glyphHeight)
                Text(glyph.meaning)
                    .font(.caption2)
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(glyph.pinyin)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(unlocked ? theme.cinnabar : theme.inkSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: cellMinHeight)
            .padding(10)
            .bnInkCardSurface(theme, cornerRadius: Self.glyphCardRadius)
            .overlay(alignment: .topTrailing) {
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(7)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(unlocked
                           ? Text("\(glyph.hanzi), \(glyph.pinyin), \(glyph.meaning)")
                           : Text("\(glyph.hanzi), \(glyph.meaning) — locked"))
    }

    private var unlockedCount: Int {
        members.lazy.filter { limits.isUnlocked(glyph: $0, proUnlocked: store.isUnlocked) }.count
    }
}
