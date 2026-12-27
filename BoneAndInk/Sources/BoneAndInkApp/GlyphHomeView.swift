import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

struct GlyphHomeView: View {
    let glyphs: [Glyph]
    let dailyGlyph: Glyph?
    @Binding var selectedGlyph: Glyph?
    @Binding var showingPaywall: Bool
    @Binding var showingSettings: Bool
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(StoreManager.self) private var store
    @State private var showingFinder = false
    @State private var pendingQuizGlyph: Glyph?
    @State private var searchQuery = ""
    @State private var showingSearch = false
    @State private var showFavoritesOnly = false
    @AppStorage("boneandink.favorites") private var favoriteIDsRaw: String = ""
    /// reduceMotion 下冻结色温迁移所用的时刻快照（进入页面时取一次，避免每秒重算）。
    @State private var frozenHour: Double = 12
    @ScaledMetric(relativeTo: .title2) private var brandTitleSize: CGFloat = 26
    @ScaledMetric(relativeTo: .largeTitle) private var heroGlyphSize: CGFloat = 44
    @ScaledMetric(relativeTo: .caption) private var heroPreviewSize: CGFloat = 22

    private let gridCategories: [GlyphCategory] = [.nature, .human, .craft, .seasons]
    private let featuredCategory: GlyphCategory = .philosophy
    private let limits = BnInkPlanLimits()

    private var favoriteIDs: Set<String> {
        Set(favoriteIDsRaw.split(separator: ",").map(String.init))
    }

    private var searchMatches: [Glyph] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = showFavoritesOnly ? glyphs.filter { favoriteIDs.contains($0.id) } : glyphs
        guard !q.isEmpty else { return showFavoritesOnly ? base : [] }
        return base.filter { g in
            g.hanzi.contains(q)
                || g.traditional.contains(q)
                || g.meaning.lowercased().contains(q)
                || FindYourGlyphView.foldedPinyin(g.pinyin).contains(q)
                || g.pinyinAlt.contains { FindYourGlyphView.foldedPinyin($0).contains(q) }
        }
    }

    /// 详情页是付费字的唯一入口：免费档碰到 65 个付费字先弹墙，不留本地暗门。
    private func openDetail(_ glyph: Glyph) {
        if limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked) {
            selectedGlyph = glyph
        } else {
            showingPaywall = true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                brandHeader
                if showingSearch || showFavoritesOnly {
                    searchAndFavoritesSection
                } else {
                    hero
                    findCharacterEntry
                    bento
                    if !store.isUnlocked { unlockBanner }
                    statusLine
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, BnRootLayout.tabBarClearance)
        }
        .background {
            ZStack {
                theme.background.ignoresSafeArea()
                BnInkPaperGrain()
            }
        }
        .bnInkTopScrollFade(theme)
        .onAppear { frozenHour = Self.hourOfDay(from: Date()) }
        .sheet(isPresented: $showingFinder, onDismiss: {
            if let glyph = pendingQuizGlyph {
                pendingQuizGlyph = nil
                openDetail(glyph)
            }
        }) {
            FindYourGlyphView(glyphs: glyphs) { glyph in
                pendingQuizGlyph = glyph
            }
            .applyTheme(theme)
        }
    }

    /// 品牌块占住 H1 位置：题材（汉字）在这里一次说清，齿轮与品牌同一行，
    /// 不再贴着状态栏悬在半空。
    private var brandHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("CHINESE CHARACTERS · 汉字")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.6)
                    .foregroundStyle(theme.cinnabar)
                HStack(alignment: .center, spacing: 10) {
                    Image("BrandMark")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Bone & Ink")
                            .font(.system(size: brandTitleSize, design: .serif))
                            .foregroundStyle(theme.ink)
                        Text(bnInkSlogan)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.inkSecondary)
                    }
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: 8) {
                Button {
                    showFavoritesOnly.toggle()
                    if showFavoritesOnly { showingSearch = false }
                } label: {
                    Image(systemName: showFavoritesOnly ? "star.fill" : "star")
                        .font(.body)
                        .foregroundStyle(showFavoritesOnly ? theme.cinnabar : theme.inkSecondary)
                        .frame(width: 44, height: 44)
                        .background(theme.card, in: Circle())
                        .overlay(Circle().stroke(theme.hairline, lineWidth: 0.5))
                        .contentShape(Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Saved characters")

                Button {
                    showingSearch.toggle()
                    if showingSearch { showFavoritesOnly = false } else { searchQuery = "" }
                } label: {
                    Image(systemName: showingSearch ? "xmark" : "magnifyingglass")
                        .font(.body)
                        .foregroundStyle(showingSearch ? theme.cinnabar : theme.inkSecondary)
                        .frame(width: 44, height: 44)
                        .background(theme.card, in: Circle())
                        .overlay(Circle().stroke(theme.hairline, lineWidth: 0.5))
                        .contentShape(Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Search characters")

                Button { showingSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.body)
                        .foregroundStyle(theme.inkSecondary)
                        .frame(width: 44, height: 44)
                        .background(theme.card, in: Circle())
                        .overlay(Circle().stroke(theme.hairline, lineWidth: 0.5))
                        .contentShape(Circle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("settingsGear")
            }
        }
    }

    private var searchAndFavoritesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showingSearch {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(theme.inkSecondary)
                    TextField("Search hanzi, pinyin, or meaning", text: $searchQuery)
                        .foregroundStyle(theme.ink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
            } else {
                Text("SAVED CHARACTERS")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.cinnabar)
            }

            if searchMatches.isEmpty {
                BnInkEmptyHint(
                    glyph: showFavoritesOnly ? "心" : "字",
                    message: showFavoritesOnly
                        ? "Tap the star on any character page to save it here."
                        : "Type a character, pinyin (e.g. ming), or English meaning."
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 10)], spacing: 10) {
                    ForEach(searchMatches, id: \.id) { glyph in
                        let unlocked = limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked)
                        Button {
                            openDetail(glyph)
                        } label: {
                            VStack(spacing: 4) {
                                Text(glyph.hanzi)
                                    .font(.system(size: 32, weight: .light, design: .serif))
                                    .foregroundStyle(theme.ink)
                                Text(glyph.pinyin)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(theme.cinnabar)
                                Text(glyph.meaning)
                                    .font(.caption2)
                                    .foregroundStyle(theme.inkSecondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
                            .overlay(alignment: .topTrailing) {
                                if !unlocked {
                                    Image(systemName: "lock.fill")
                                        .font(.caption2)
                                        .foregroundStyle(theme.inkSecondary)
                                        .padding(6)
                                }
                            }
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
        }
    }

    private var findCharacterEntry: some View {
        Button { showingFinder = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Find your character")
                        .font(.headline)
                        .foregroundStyle(theme.ink)
                    Text(finderSubtitle)
                        .font(.caption)
                        .foregroundStyle(theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(theme.cinnabar)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    /// 与测验页同一口径：免费档只从 15 个免费字匹配，Pro 才匹配全部 80 字。
    private var finderSubtitle: LocalizedStringKey {
        if store.isUnlocked {
            return "Three questions · matched from all 80 characters"
        }
        return "Three questions · matched from the 15 free characters · Pro matches all 80"
    }

    private var hero: some View {
        Group {
            if let glyph = dailyGlyph {
                // 整张卡即入口：主行动必须占满视觉主体，而不是藏在角落的一行小字。
                Button {
                    openDetail(glyph)
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: BnInkRadius.hero).fill(theme.card)
                        artworkLayer(for: glyph)
                        daylightTint
                        legibilityFade

                        VStack(alignment: .leading, spacing: 10) {
                            Text("GLYPH OF THE DAY")
                                .font(.caption.weight(.semibold))
                                .tracking(1.4)
                                .foregroundStyle(theme.cinnabar)
                            HStack(alignment: .bottom, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(glyph.hanzi)
                                        .font(.system(size: heroGlyphSize, weight: .light, design: .serif))
                                        .foregroundStyle(theme.ink)
                                    Text(glyph.meaning)
                                        .font(.subheadline)
                                        .foregroundStyle(theme.inkSecondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 6) {
                                    heroEvolutionPreview(for: glyph)
                                    Label("Evolution", systemImage: "arrow.right")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(theme.celadon)
                                }
                            }
                        }
                        .padding(18)
                    }
                    .frame(height: 236)
                    .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.hero))
                    .overlay(RoundedRectangle(cornerRadius: BnInkRadius.hero).stroke(theme.hairline, lineWidth: 0.5))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Glyph of the day: \(glyph.hanzi), \(glyph.meaning). Open evolution.")
                .accessibilityIdentifier("heroGlyph")
            }
        }
    }

    /// 首页 Hero 的 甲骨 → 篆 → 楷 微缩字形预告：不用进详情页就知道这个字有三千年演变。
    private func heroEvolutionPreview(for glyph: Glyph) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(glyph.stages.enumerated()), id: \.offset) { index, stage in
                if index > 0 {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 7, weight: .semibold))
                        .foregroundStyle(theme.inkSecondary)
                }
                GlyphPathCanvas(
                    stage: stage,
                    fallback: glyph.hanzi,
                    lineWidth: 0.9,
                    fontName: heroFontName(for: stage.era),
                    fontText: glyph.fontText(for: stage.era),
                    preferFont: true
                )
                .frame(width: heroPreviewSize, height: heroPreviewSize)
            }
        }
        .accessibilityHidden(true)
    }

    private func heroFontName(for era: GlyphEra) -> String? {
        switch era {
        case .oracle: return "Oracular"
        case .seal: return "ShuowenSeal-Regular"
        case .modern: return "BnInkKai"
        }
    }

    /// 首页主视觉直接用生成的水墨插画。顶对齐裁切：这批稿子的构图是「留白在上、景物在下」，
    /// 日轮月轮都在画面上三分之一，居中裁会把它们切成半圆。
    private func artworkLayer(for glyph: Glyph) -> some View {
        GeometryReader { geo in
            Group {
                if let name = glyph.artwork.imageName, let art = UIImage(named: name) {
                    Image(uiImage: art)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                        .clipped()
                } else {
                    theme.background
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// 昼夜色温迁移压在插画上：分钟级刷新（不是 1 秒重绘），reduceMotion 时冻结在进入页面时的时段。
    private var daylightTint: some View {
        TimelineView(.periodic(from: Date(timeIntervalSince1970: 0), by: 60)) { context in
            let hour = reduceMotion ? frozenHour : Self.hourOfDay(from: context.date)
            let golden = Self.goldenWeight(hour: hour)
            ZStack {
                theme.celadon.opacity(0.17 * (1 - golden))
                theme.cinnabar.opacity(0.14 * golden)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 纸色渐变：下缘压到不透明，让 GLYPH OF THE DAY、汉字、字义与 Evolution 全部落在纸上读。
    private var legibilityFade: some View {
        LinearGradient(
            stops: [
                .init(color: theme.card.opacity(0), location: 0.26),
                .init(color: theme.card.opacity(0.35), location: 0.46),
                .init(color: theme.card.opacity(0.86), location: 0.64),
                .init(color: theme.card.opacity(1), location: 0.76),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
    }

    private static func hourOfDay(from date: Date) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60.0
    }

    /// 昼夜色温权重：1 = Golden Hour（暖），0 = Blue Hour（冷）。分段 smoothstep 插值。
    private static func goldenWeight(hour: Double) -> Double {
        let h = ((hour.truncatingRemainder(dividingBy: 24)) + 24).truncatingRemainder(dividingBy: 24)
        let keys: [(hour: Double, weight: Double)] = [
            (0.0, 0.0), (4.5, 0.0), (6.0, 0.20), (8.0, 0.55), (12.0, 0.65),
            (16.5, 0.95), (17.8, 1.0), (19.5, 0.35), (21.0, 0.0), (24.0, 0.0),
        ]
        for index in 0..<(keys.count - 1) {
            let start = keys[index]
            let end = keys[index + 1]
            if h >= start.hour && h <= end.hour {
                let t = end.hour > start.hour ? (h - start.hour) / (end.hour - start.hour) : 1
                let eased = t * t * (3 - 2 * t)
                return start.weight + (end.weight - start.weight) * eased
            }
        }
        return 0
    }

    private var unlockBanner: some View {
        Button { showingPaywall = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Unlock all 80 characters")
                        .font(.headline)
                    Text("All 80 characters · illustrations · watermark-free export")
                        .font(.caption)
                        .opacity(0.85)
                }
                Spacer()
                Image(systemName: "lock.open.fill")
                    .font(.title3)
            }
            .foregroundStyle(theme.cinnabarButtonForeground)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var bento: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("EXPLORE BY THEME")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(gridCategories, id: \.self) { category in
                    categoryCard(category)
                }
            }
            categoryCard(featuredCategory)
        }
    }

    private func categoryCard(_ category: GlyphCategory) -> some View {
        NavigationLink(value: category) {
            ZStack(alignment: .bottomTrailing) {
                // 所见即所得：每张主题卡右下角嵌一枚极淡甲骨文水印字形，不读英文也能识别主题。
                Text(categoryOracleWatermark(category))
                    .font(.custom("Oracular", size: 50))
                    .foregroundStyle(theme.ink.opacity(theme.appearance == .dark ? 0.08 : 0.055))
                    .offset(x: -18, y: 6)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    Text(LocalizedStringKey(category.displayName))
                        .font(.headline)
                        .foregroundStyle(theme.ink)
                    HStack(spacing: 4) {
                        Text("\(GlyphAggregation.count(in: glyphs, category: category))")
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("characters")
                    }
                    .font(.caption)
                    .foregroundStyle(theme.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
            .clipped()
            .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.inkSecondary)
                    .padding(12)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func categoryOracleWatermark(_ category: GlyphCategory) -> String {
        switch category {
        case .nature: return "山"
        case .human: return "人"
        case .craft: return "鼎"
        case .seasons: return "雪"
        case .philosophy: return "吉"
        }
    }

    private var statusLine: some View {
        Text(BnInkPlanLimits().freeStatusLine(in: glyphs))
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(theme.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
    }
}
