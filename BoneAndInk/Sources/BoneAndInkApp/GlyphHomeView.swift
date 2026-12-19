import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

struct GlyphHomeView: View {
    let glyphs: [Glyph]
    let dailyGlyph: Glyph?
    @Binding var selectedGlyph: Glyph?
    @Binding var showingPaywall: Bool
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(StoreManager.self) private var store
    @State private var showingFinder = false
    /// reduceMotion 下冻结色温迁移所用的时刻快照（进入页面时取一次，避免每秒重算）。
    @State private var frozenHour: Double = 12

    private let categories: [GlyphCategory] = [.nature, .human, .craft, .philosophy, .seasons]
    private let limits = BnInkPlanLimits()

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
                Text(bnInkSlogan)
                    .font(.caption.weight(.medium))
                    .tracking(0.3)
                    .foregroundStyle(theme.inkSecondary)
                hero
                findCharacterEntry
                bento
                if !store.isUnlocked { unlockBanner }
                statusLine
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(theme.background.ignoresSafeArea())
        .onAppear { frozenHour = Self.hourOfDay(from: Date()) }
        .sheet(isPresented: $showingFinder) {
            FindYourGlyphView(glyphs: glyphs) { glyph in
                openDetail(glyph)
            }
            .applyTheme(theme)
        }
    }

    private var findCharacterEntry: some View {
        Button { showingFinder = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Find your character")
                        .font(.headline)
                        .foregroundStyle(theme.ink)
                    Text("Three questions · one of 80 characters")
                        .font(.caption)
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(theme.cinnabar)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.cinnabar.opacity(0.35), lineWidth: 0.5))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var hero: some View {
        Group {
            if let glyph = dailyGlyph {
                // 整张卡即入口：主行动必须占满视觉主体，而不是藏在角落的一行小字。
                Button {
                    openDetail(glyph)
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: 20).fill(theme.card)
                        // 背景层：低饱和水墨远山随昼夜时段做 Golden → Blue Hour 色温迁移。
                        heroMountains

                        // 用字库自带的四档字形做淡墨底图，不依赖外部插画。
                        HStack(spacing: 0) {
                            ForEach(Array(glyph.stages.enumerated()), id: \.offset) { _, stage in
                                GlyphPathCanvas(
                                    stage: stage,
                                    fallback: glyph.hanzi,
                                    lineWidth: 1.0,
                                    fontName: fontName(for: stage.era),
                                    fontText: glyph.fontText(for: stage.era),
                                    preferFont: true
                                )
                                    .opacity(0.10)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 30)
                            }
                        }
                        .padding(.horizontal, 10)

                        LinearGradient(
                            colors: [theme.card.opacity(0.05), theme.card.opacity(0.92), theme.card],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        VStack(alignment: .leading, spacing: 10) {
                            Text("GLYPH OF THE DAY")
                                .font(.caption.weight(.semibold))
                                .tracking(1.4)
                                .foregroundStyle(theme.cinnabar)
                            HStack(alignment: .bottom, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(glyph.hanzi)
                                        .font(.system(size: 44, weight: .light, design: .serif))
                                        .foregroundStyle(theme.ink)
                                    Text(glyph.meaning)
                                        .font(.subheadline)
                                        .foregroundStyle(theme.inkSecondary)
                                }
                                Spacer()
                                Label("Evolution", systemImage: "arrow.right")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(theme.celadon)
                            }
                        }
                        .padding(18)
                    }
                    .frame(minHeight: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.hairline, lineWidth: 0.5))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    /// Hero 背景水墨远山：按时钟做分钟级低饱和色温缓移（无高频闪烁），
    /// reduceMotion 时暂停时间线并冻结在进入页面时的时段色温。
    private var heroMountains: some View {
        TimelineView(.animation(minimumInterval: 1.0, paused: reduceMotion)) { context in
            let hour = reduceMotion ? frozenHour : Self.hourOfDay(from: context.date)
            HeroInkMountains(goldenWeight: Self.goldenWeight(hour: hour))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

    private func fontName(for era: GlyphEra) -> String? {
        switch era {
        case .oracle: return "Oracular"
        case .seal: return "ShuowenSeal-Regular"
        case .modern: return "BnInkKai"
        }
    }

    private var unlockBanner: some View {
        Button { showingPaywall = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Unlock all 80 characters")
                        .font(.headline)
                    Text("One-time purchase · keep the 15 free ones")
                        .font(.caption)
                        .opacity(0.85)
                }
                Spacer()
                Image(systemName: "lock.open.fill")
                    .font(.title3)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: 14))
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
                ForEach(categories, id: \.self) { category in
                    NavigationLink(value: category) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(category.displayName)
                                .font(.headline)
                                .foregroundStyle(theme.ink)
                            HStack(spacing: 4) {
                                Text("\(GlyphAggregation.count(in: glyphs, category: category))")
                                    .monospacedDigit()
                                Text("characters")
                            }
                            .font(.caption)
                            .foregroundStyle(theme.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.hairline, lineWidth: 0.5))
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
            }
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

// MARK: - Hero 背景淡墨远山（低饱和 Golden → Blue Hour 色温迁移）

/// 三层柔焦远山，仅用主题 cinnabar（暖金）/ celadon（冷青）在极低透明度下交叉淡入淡出，
/// 并以遮罩压在后半程淡出，绝不遮挡底部主标题与汉字。
private struct HeroInkMountains: View {
    @Environment(\.bnInkTheme) private var theme
    /// 1 = 暖金时段，0 = 冷蓝时段。
    let goldenWeight: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                ridge(width: w, height: h, baseline: 0.60, amplitude: 0.15, frequency: 1.15, phase: 0.4)
                    .fill(theme.celadon)
                    .opacity(0.14 * (1 - goldenWeight))
                ridge(width: w, height: h, baseline: 0.68, amplitude: 0.17, frequency: 0.9, phase: 2.1)
                    .fill(theme.cinnabar)
                    .opacity(0.12 * goldenWeight)
                ridge(width: w, height: h, baseline: 0.76, amplitude: 0.14, frequency: 1.5, phase: 4.0)
                    .fill(theme.ink)
                    .opacity(0.045)
            }
            .blur(radius: 7)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.45),
                        .init(color: .clear, location: 0.82),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .allowsHitTesting(false)
    }

    private func ridge(
        width: CGFloat,
        height: CGFloat,
        baseline: CGFloat,
        amplitude: CGFloat,
        frequency: Double,
        phase: Double
    ) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: height))
        let steps = 28
        for step in 0...steps {
            let u = Double(step) / Double(steps)
            let wave = 0.5 + 0.5 * sin(u * frequency * 2 * Double.pi + phase)
            let y = height * (baseline - amplitude * CGFloat(wave))
            path.addLine(to: CGPoint(x: width * CGFloat(u), y: y))
        }
        path.addLine(to: CGPoint(x: width, y: height))
        path.closeSubpath()
        return path
    }
}
