import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkUI

/// 导出工作台：插画分享卡 / 学习笔记卡 / 满屏 Pure Ink 壁纸 / 纹身模板稿，`ImageRenderer` @3x 出图后走原生分享面板。
/// 由 `GlyphDetailView` 以 sheet 呼出并带入当前汉字（见 HANDOFF §20）。
struct ShareCardView: View {
    let glyphs: [Glyph]
    // 卡片主题只属于工作台预览：切主题不再回写全局 @AppStorage 主题。
    @State private var cardTheme: BnInkTheme
    // 工作台外壳（导航栏、控件、付费墙）跟随全局主题；卡片主题只在预览卡与导出图里生效。
    @Environment(\.bnInkTheme) private var shellTheme
    @Environment(StoreManager.self) private var store
    enum ShareStyle: String, CaseIterable, Identifiable {
        case illustrated
        case study
        case pureInk
        case tattoo
        case reel
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .illustrated: return "Illustrated"
            case .study: return "Study"
            case .pureInk: return "Pure Ink"
            case .tattoo: return "Stencil"
            case .reel: return "4s Reel"
            }
        }
    }

    enum TattooPlacement: String, CaseIterable, Identifiable {
        case wrist, forearm, collarbone, nape
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .wrist: return "Wrist"
            case .forearm: return "Forearm"
            case .collarbone: return "Collarbone"
            case .nape: return "Nape"
            }
        }
    }

    @State private var glyphId: String
    @State private var tall = false
    @State private var style: ShareStyle
    @State private var shareItems: [Any] = []
    @State private var tattooEra: GlyphEra = .oracle
    @State private var tattooPlacement: TattooPlacement = .forearm
    @State private var tattooSizeCm: Int = 5
    @State private var tattooMetric: Bool = true
    @State private var thermalStencilMode: Bool = false
    @State private var pureInkEra: GlyphEra = .modern
    @State private var useCompound: Bool = false
    @State private var secondGlyphId: String = "shui"
    @State private var sealRedOnWhite: Bool = true
    @State private var showLockClockGuide: Bool = true
    @State private var reelIncludeAudio: Bool = true
    @State private var isExportingReel: Bool = false
    @State private var reelProgress: Double = 0
    @State private var reelTask: Task<Void, Never>?
    @State private var reelError: String?
    @State private var zoom: CGFloat = 1.0
    @State private var showingPaywall = false

    private static let compoundPresets: [(first: String, second: String, label: String)] = [
        ("shan", "shui", "山水"),
        ("ming", "yue", "明月"),
        ("xin", "an", "心安"),
        ("chun", "qiu", "春秋"),
        ("zhi", "xing-2", "知行"),
        ("feng", "lin", "风林"),
    ]

    /// 由详情页呼出时带入当前字与目标样式；工作台不传，仍从插画卡开始。
    init(
        glyphs: [Glyph],
        theme: BnInkTheme,
        initialGlyph: Glyph? = nil,
        initialStyle: ShareStyle = .illustrated
    ) {
        self.glyphs = glyphs
        _cardTheme = State(initialValue: theme)
        _glyphId = State(initialValue: initialGlyph?.id ?? "ming")
        _style = State(initialValue: initialStyle)
    }

    private var glyph: Glyph? { glyphs.first { $0.id == glyphId } ?? glyphs.first }
    private var secondGlyph: Glyph? { glyphs.first { $0.id == secondGlyphId } }

    private var previewAspect: CGFloat {
        switch style {
        case .illustrated: return 2.0 / 3.0
        case .tattoo: return 4.0 / 5.0
        case .pureInk: return 1320.0 / 2868.0
        case .study: return tall ? 9.0 / 16.0 : 3.0 / 4.0
        case .reel: return 9.0 / 16.0
        }
    }

    private var previewMaxHeight: CGFloat {
        (style == .pureInk || style == .reel) ? 420 : .infinity
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let glyph {
                    card(for: glyph)
                        .frame(maxWidth: 320, maxHeight: previewMaxHeight)
                        .aspectRatio(previewAspect, contentMode: .fit)
                }
                controls
                    .sheet(isPresented: $showingPaywall) {
                        PaywallView(glyphs: glyphs)
                            .applyTheme(shellTheme)
                    }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(shellTheme.background.ignoresSafeArea())
        .sheet(isPresented: Binding(
            get: { !self.shareItems.isEmpty },
            set: { presented in if !presented { self.shareItems = [] } }
        )) {
            ActivityShareSheet(items: shareItems) { completed in
                // 只有用户真的完成了分享才记一次索评计数；点取消不算。
                if completed { ReviewGate.recordShare() }
            }
            .applyTheme(shellTheme)
        }
    }

    @ViewBuilder
    private func card(for glyph: Glyph, isExporting: Bool = false) -> some View {
        switch style {
        case .illustrated: illustratedCard(for: glyph)
        case .study: studyCard(for: glyph)
        case .pureInk: pureInkWallpaper(for: glyph, isExporting: isExporting)
        case .tattoo: tattooPreview(for: glyph)
        case .reel: reelPreviewCard(for: glyph)
        }
    }

    private func artworkImage(for glyph: Glyph) -> UIImage? {
        guard let name = glyph.artwork.imageName else { return nil }
        return UIImage(named: name)
    }

    /// 分享主卡：水墨插画满幅，甲骨文压在画上——这一张要讲完产品的原句：
    /// 「这个字里藏着一幅 3000 年前的画」。信息密度让给 Study 卡。
    private func illustratedCard(for glyph: Glyph) -> some View {
        ZStack {
            if let art = artworkImage(for: glyph) {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
            } else {
                cardTheme.background
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .overlay(alignment: .topLeading) {
            brandChip
                .padding(12)
        }
        .overlay(alignment: .center) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                // 移除压在画心上的 150pt 实心大圆，改用左下宣纸题跋甲骨印条，完整露出水墨画意境。
                HStack(alignment: .bottom, spacing: 10) {
                    oracleColophonBadge(for: glyph)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 10)
                footnote(for: glyph)
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous).stroke(cardTheme.hairline, lineWidth: 0.5))
    }

    /// 左下宣纸题跋甲骨印条：不遮挡画心主体，保留清晰的 3000 年古形视觉锚点。
    private func oracleColophonBadge(for glyph: Glyph) -> some View {
        HStack(spacing: 8) {
            GlyphPathCanvas(
                stage: glyph.stage(for: .oracle),
                fallback: glyph.hanzi,
                lineWidth: 1.4,
                fontName: fontName(for: .oracle),
                fontText: glyph.fontText(for: .oracle),
                preferFont: true,
                foreground: cardTheme.ink
            )
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("ORACLE BONE")
                    .font(.system(size: 7.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(cardTheme.cinnabar)
                Text("~1200 BCE")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(cardTheme.inkSecondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(cardTheme.card.opacity(0.92), in: RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous).stroke(cardTheme.cinnabar.opacity(0.4), lineWidth: 0.75))
    }

    private var brandChip: some View {
        HStack(spacing: 5) {
            Image("BrandMark")
                .resizable()
                .scaledToFill()
                .frame(width: 14, height: 14)
                .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
            Text("BONE & INK")
                .font(.system(size: 8, weight: .bold))
                .tracking(1.3)
                .foregroundStyle(cardTheme.ink)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(cardTheme.card.opacity(0.88), in: Capsule())
    }

    /// 甲骨形压在插画上：米白墨圈托底，否则笔画和画里的山石水纹糊在一起。
    private func oracleMark(for glyph: Glyph) -> some View {
        ZStack {
            Circle()
                .fill(cardTheme.background.opacity(0.86))
            Circle()
                .stroke(cardTheme.cinnabar.opacity(0.55), lineWidth: 0.75)
                .padding(3)
            GlyphPathCanvas(
                stage: glyph.stage(for: .oracle),
                fallback: glyph.hanzi,
                lineWidth: 1.6,
                fontName: fontName(for: .oracle),
                fontText: glyph.fontText(for: .oracle),
                preferFont: true,
                foreground: cardTheme.ink
            )
            .padding(20)
        }
        .frame(width: 150, height: 150)
        .shadow(color: cardTheme.ink.opacity(0.18), radius: 10, y: 4)
    }

    private func footnote(for glyph: Glyph) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(glyph.hanzi)
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .foregroundStyle(cardTheme.ink)
                VStack(alignment: .leading, spacing: 1) {
                    Text(glyph.pinyin)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(cardTheme.cinnabar)
                    Text(glyph.meaning)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(cardTheme.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            if let intent = glyph.intent {
                Text(intent)
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(cardTheme.inkSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle()
                .fill(cardTheme.hairline)
                .frame(height: 0.5)
            evolutionStrip(for: glyph)
        }
        .padding(14)
        .background(cardTheme.card.opacity(0.94), in: RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous).stroke(cardTheme.hairline, lineWidth: 0.5))
    }

    // MARK: - 纹身师热转印交付包（Thermal Stencil Deliverable）

    private func tattooPreview(for glyph: Glyph) -> some View {
        let isThermal = thermalStencilMode
        let bg: Color = isThermal ? .white : cardTheme.card
        let ink: Color = isThermal ? .black : cardTheme.ink
        let sizeText = tattooMetric
            ? "\(tattooSizeCm) cm"
            : String(format: "%.1f in", Double(tattooSizeCm) / 2.54)

        return ZStack {
            bg
            if !isThermal {
                stencilPlacement
                    .allowsHitTesting(false)
                physicalRulerOverlay(sizeText: sizeText)
                    .allowsHitTesting(false)
            }

            VStack(spacing: 8) {
                if !isThermal {
                    Text("TATTOO & SEAL STENCIL · \(sizeText.uppercased())")
                        .font(.system(size: 8, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(cardTheme.inkSecondary)
                }
                Spacer(minLength: 0)
                GlyphPathCanvas(
                    stage: glyph.stage(for: tattooEra),
                    fallback: glyph.hanzi,
                    lineWidth: isThermal ? 2.6 : 2.0,
                    fontName: fontName(for: tattooEra),
                    fontText: glyph.fontText(for: tattooEra),
                    preferFont: true,
                    foreground: ink
                )
                .frame(width: 186, height: 186)
                .scaleEffect(zoom)
                Spacer(minLength: 0)
                if !isThermal {
                    HStack(spacing: 6) {
                        Text(glyph.hanzi)
                            .font(.system(size: 10, weight: .semibold, design: .serif))
                            .foregroundStyle(cardTheme.cinnabarButtonForeground)
                            .frame(width: 20, height: 20)
                            .background(cardTheme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
                        Text(glyph.traditional != glyph.hanzi
                             ? "\(glyph.pinyin) · Trad. \(glyph.traditional) · \(glyph.meaning)"
                             : "\(glyph.pinyin) · \(glyph.meaning)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(cardTheme.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        Text("BONE & INK")
                            .font(.system(size: 7, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(cardTheme.inkSecondary)
                    }
                    .padding(.horizontal, 2)
                }
            }
            .padding(isThermal ? 24 : 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private func physicalRulerOverlay(sizeText: String) -> some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                let tickColor = cardTheme.ink.opacity(0.24)
                let step: CGFloat = 12
                var x: CGFloat = 20
                var idx = 0
                while x < size.width - 14 {
                    let h: CGFloat = idx % 5 == 0 ? 8 : 4
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: h)), with: .color(tickColor))
                    x += step
                    idx += 1
                }
                var y: CGFloat = 20
                idx = 0
                while y < size.height - 14 {
                    let w: CGFloat = idx % 5 == 0 ? 8 : 4
                    ctx.fill(Path(CGRect(x: 0, y: y, width: w, height: 0.6)), with: .color(tickColor))
                    y += step
                    idx += 1
                }
            }
            .overlay(alignment: .topLeading) {
                Text(sizeText)
                    .font(.system(size: 7, weight: .bold, design: .monospaced))
                    .foregroundStyle(cardTheme.inkSecondary)
                    .padding(.leading, 10)
                    .padding(.top, 10)
            }
        }
    }

    /// 4 处极简建筑线稿部位轮廓（无肤色争议，提供真实比例参照）。
    private var stencilPlacement: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                switch tattooPlacement {
                case .wrist:
                    RoundedRectangle(cornerRadius: w * 0.25, style: .continuous)
                        .stroke(cardTheme.ink.opacity(0.10), lineWidth: 0.75)
                        .frame(width: w * 0.48, height: h * 1.1)
                case .forearm:
                    RoundedRectangle(cornerRadius: w * 0.42, style: .continuous)
                        .stroke(cardTheme.ink.opacity(0.10), lineWidth: 0.75)
                        .frame(width: w * 0.66, height: h * 1.14)
                        .rotationEffect(.degrees(-7))
                case .collarbone:
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.08, y: h * 0.34))
                        p.addQuadCurve(to: CGPoint(x: w * 0.92, y: h * 0.34), control: CGPoint(x: w * 0.5, y: h * 0.42))
                    }
                    .stroke(cardTheme.ink.opacity(0.12), lineWidth: 0.8)
                case .nape:
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.26, y: h * 0.06))
                        p.addQuadCurve(to: CGPoint(x: w * 0.14, y: h * 0.92), control: CGPoint(x: w * 0.30, y: h * 0.50))
                        p.move(to: CGPoint(x: w * 0.74, y: h * 0.06))
                        p.addQuadCurve(to: CGPoint(x: w * 0.86, y: h * 0.92), control: CGPoint(x: w * 0.70, y: h * 0.50))
                    }
                    .stroke(cardTheme.ink.opacity(0.11), lineWidth: 0.8)
                }
            }
            .frame(width: w, height: h)
        }
    }

    private var tattooControls: some View {
        VStack(spacing: 10) {
            CapsuleSegmentedPicker(
                options: [
                    CapsuleOption(value: GlyphEra.oracle, title: "Oracle"),
                    CapsuleOption(value: GlyphEra.seal, title: "Seal"),
                    CapsuleOption(value: GlyphEra.modern, title: "Modern"),
                ],
                selection: $tattooEra,
                theme: shellTheme
            )
            CapsuleSegmentedPicker(
                options: TattooPlacement.allCases.map { CapsuleOption(value: $0, title: $0.title) },
                selection: $tattooPlacement,
                theme: shellTheme
            )
            HStack(spacing: 8) {
                ForEach([3, 5, 8], id: \.self) { cm in
                    let active = tattooSizeCm == cm
                    Button {
                        tattooSizeCm = cm
                        GlyphHaptics.shared.ratchet()
                    } label: {
                        Text(tattooMetric ? "\(cm) cm" : String(format: "%.1f in", Double(cm) / 2.54))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(active ? shellTheme.background : shellTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(active ? shellTheme.ink : shellTheme.card, in: Capsule())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
                Spacer()
                Button {
                    tattooMetric.toggle()
                } label: {
                    Text(tattooMetric ? "cm → in" : "in → cm")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(shellTheme.celadon)
                        .frame(minHeight: 36)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            Toggle("Thermal Stencil (pure black on white)", isOn: $thermalStencilMode)
                .font(.caption.weight(.medium))
                .tint(shellTheme.cinnabar)
            HStack(spacing: 10) {
                Image(systemName: "minus.magnifyingglass")
                    .foregroundStyle(shellTheme.inkSecondary)
                Slider(value: $zoom, in: 0.75...1.5)
                    .tint(shellTheme.cinnabar)
                    .accessibilityLabel("Glyph size")
                Image(systemName: "plus.magnifyingglass")
                    .foregroundStyle(shellTheme.inkSecondary)
            }
        }
    }

    private func studyCard(for glyph: Glyph) -> some View {
        VStack(spacing: 10) {
            brandLockup

            Spacer(minLength: 4)

            GlyphPathCanvas(
                stage: glyph.stage(for: .modern),
                fallback: glyph.hanzi,
                fontName: fontName(for: .modern),
                fontText: glyph.fontText(for: .modern),
                preferFont: true,
                foreground: cardTheme.ink
            )
                .frame(maxWidth: 160, maxHeight: 160)

            Text("\(glyph.pinyin) · \(glyph.meaning)")
                .font(.caption.weight(.medium))
                .foregroundStyle(cardTheme.inkSecondary)

            Text(glyph.formula.map(\.hanzi).joined(separator: " + ") + " → " + glyph.meaning)
                .font(.footnote)
                .foregroundStyle(cardTheme.inkSecondary)
                .lineLimit(1)

            evolutionStrip(for: glyph)

            if let intent = glyph.intent {
                Text(intent)
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .multilineTextAlignment(.center)
                    .foregroundStyle(cardTheme.inkSecondary)
                    .lineLimit(2)
            }

            if let sw = glyph.shuowen {
                HStack(alignment: .top, spacing: 6) {
                    Text(sw.liushuGloss)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(cardTheme.cinnabarButtonForeground)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(cardTheme.cinnabar, in: Capsule())
                    // 不写「old form 川」：79 条字头里 20 条是繁体或异体（云→雲、星→曟），
                    // 用今字充作古形只会误导，古形本来就有上方的篆形可看。
                    Text("Shuowen Jiezi, 121 CE")
                        .font(.system(size: 10, design: .serif))
                        .foregroundStyle(cardTheme.inkSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(20)
        .background(cardTheme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(cardTheme.hairline, lineWidth: 0.5))
    }

    /// Pure Ink 壁纸：使用随包真古字体（Oracular / ShuowenSeal / BnInkKai），
    /// 支持 Pro 双字词组合 + 程序化小篆朱砂闲章 + 预览态锁屏时钟安全区参考虚线（导出自动隐藏）。
    private func pureInkWallpaper(for glyph: Glyph, isExporting: Bool = false) -> some View {
        let resolvedFont = fontName(for: pureInkEra) ?? "BnInkKai"
        let partner = (useCompound && store.isUnlocked) ? secondGlyph : nil

        return ZStack {
            cardTheme.background
            RadialGradient(
                colors: [cardTheme.ink.opacity(0.09), cardTheme.cinnabar.opacity(0.05), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 620
            )
            VStack(spacing: 12) {
                Spacer(minLength: 96)
                if let partner {
                    VStack(spacing: 4) {
                        Text(glyph.fontText(for: pureInkEra))
                            .font(.custom(resolvedFont, size: 128))
                            .foregroundStyle(cardTheme.ink)
                        Text(partner.fontText(for: pureInkEra))
                            .font(.custom(resolvedFont, size: 128))
                            .foregroundStyle(cardTheme.ink)
                    }
                    HStack(spacing: 10) {
                        cinnabarSealStamp(text: "\(glyph.hanzi)\(partner.hanzi)")
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(glyph.hanzi) \(glyph.meaning) · \(partner.hanzi) \(partner.meaning)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(cardTheme.inkSecondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                } else {
                    Text(glyph.fontText(for: pureInkEra))
                        .font(.custom(resolvedFont, size: 196))
                        .foregroundStyle(cardTheme.ink)
                        .minimumScaleFactor(0.5)
                    HStack(spacing: 8) {
                        cinnabarSealStamp(text: glyph.hanzi)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(glyph.pinyin)
                                .font(.title3.weight(.medium))
                                .foregroundStyle(cardTheme.cinnabar)
                            Text(glyph.meaning)
                                .font(.subheadline)
                                .foregroundStyle(cardTheme.inkSecondary)
                        }
                    }
                }
                Spacer()
                if !store.isUnlocked {
                    HStack(spacing: 6) {
                        Image("BrandMark")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 16, height: 16)
                            .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
                        Text("BONE & INK")
                            .font(.system(size: 8, weight: .bold))
                            .tracking(1.4)
                            .foregroundStyle(cardTheme.inkSecondary)
                        Spacer()
                        Text(bnInkSlogan)
                            .font(.system(size: 7, weight: .medium))
                            .foregroundStyle(cardTheme.inkSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                }
            }

            // 预览态锁屏时钟安全区参考虚线（导出 PNG 时自动隐藏）
            if !isExporting && showLockClockGuide {
                VStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(cardTheme.inkSecondary.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .frame(height: 62)
                        .overlay {
                            Text("09:41 · LOCK SCREEN CLOCK ZONE")
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(cardTheme.inkSecondary.opacity(0.55))
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 26)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 程序化小篆朱砂方印（支持朱文/白文切换）。
    private func cinnabarSealStamp(text: String) -> some View {
        Text(text)
            .font(.custom("ShuowenSeal-Regular", size: text.count > 1 ? 13 : 18))
            .foregroundStyle(sealRedOnWhite ? cardTheme.cinnabar : cardTheme.cinnabarButtonForeground)
            .frame(width: 30, height: 30)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(sealRedOnWhite ? Color.clear : cardTheme.cinnabar)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(cardTheme.cinnabar, lineWidth: 1.5)
            )
            .rotationEffect(.degrees(-2))
    }

    private func reelPreviewCard(for glyph: Glyph) -> some View {
        ZStack {
            cardTheme.background
            if let art = artworkImage(for: glyph) {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
                    .opacity(0.35)
            }
            VStack(spacing: 14) {
                Text("4-SECOND EVOLUTION REEL · 9:16 MP4")
                    .font(.system(size: 8.5, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(cardTheme.cinnabar)
                Spacer()
                HStack(spacing: 14) {
                    ForEach(GlyphEra.timelineOrder, id: \.self) { era in
                        VStack(spacing: 4) {
                            Text(glyph.fontText(for: era))
                                .font(.custom(fontName(for: era) ?? "BnInkKai", size: 42))
                                .foregroundStyle(era == .oracle ? cardTheme.cinnabar : cardTheme.ink)
                            Text(eraShort(era))
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(cardTheme.inkSecondary)
                        }
                    }
                }
                Text("\(glyph.pinyin) · \(glyph.meaning)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(cardTheme.ink)
                Text(glyph.insight)
                    .font(.caption2)
                    .foregroundStyle(cardTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 16)
                Spacer()
                if isExportingReel {
                    ProgressView(value: reelProgress)
                        .tint(cardTheme.cinnabar)
                        .padding(.horizontal, 28)
                }
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous).stroke(cardTheme.hairline, lineWidth: 0.5))
    }

    private var brandLockup: some View {
        HStack(spacing: 9) {
            Image("BrandMark")
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous).stroke(cardTheme.hairline, lineWidth: 0.5))

            VStack(alignment: .leading, spacing: 1) {
                Text("BONE & INK")
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(cardTheme.ink)
                Text(bnInkSlogan)
                    .font(.system(size: 7, weight: .medium))
                    .tracking(0.3)
                    .foregroundStyle(cardTheme.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer()
            Text("3,000 YEARS")
                .font(.system(size: 7, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(cardTheme.cinnabar)
        }
    }

    private func evolutionStrip(for glyph: Glyph) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(glyph.stages.enumerated()), id: \.offset) { _, stage in
                VStack(spacing: 2) {
                    GlyphPathCanvas(
                        stage: stage,
                        fallback: glyph.hanzi,
                        lineWidth: 1.0,
                        fontName: fontName(for: stage.era),
                        fontText: glyph.fontText(for: stage.era),
                        preferFont: true,
                        foreground: cardTheme.ink
                    )
                    .frame(width: 30, height: 30)
                    Text(eraShort(stage.era))
                        .font(.system(size: 7, weight: .medium))
                        .tracking(0.4)
                        .foregroundStyle(cardTheme.inkSecondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 2)
    }

    private func fontName(for era: GlyphEra) -> String? {
        switch era {
        case .oracle: return "Oracular"
        case .seal: return "ShuowenSeal-Regular"
        case .modern: return "BnInkKai"
        }
    }

    private func eraShort(_ era: GlyphEra) -> LocalizedStringKey {
        switch era {
        case .oracle: return "ORACLE"
        case .seal: return "SEAL"
        case .modern: return "MODERN"
        }
    }

    private var exportSize: CGSize {
        switch style {
        case .illustrated: return CGSize(width: 340, height: 510)
        case .tattoo: return CGSize(width: 360, height: 450)
        case .pureInk: return CGSize(width: 440, height: 956)
        case .study: return CGSize(width: 360, height: tall ? 640 : 480)
        case .reel: return CGSize(width: 360, height: 640)
        }
    }

    @MainActor
    private func renderCard(_ glyph: Glyph) -> UIImage {
        let size = exportSize
        let content = card(for: glyph, isExporting: true)
            .environment(\.bnInkTheme, cardTheme)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage ?? UIImage()
    }

    private var exportCaption: LocalizedStringKey {
        switch style {
        case .illustrated: return "High-resolution PNG · 1020 × 1530 (2:3)"
        case .tattoo: return thermalStencilMode
            ? "Thermal Printer PNG · Pure Black on White · 1080 × 1350"
            : "High-resolution PNG · 1080 × 1350 (4:5)"
        case .pureInk: return "High-resolution PNG · 1320 × 2868 (full-screen iPhone)"
        case .study: return "High-resolution PNG · 1080 × 1440 or 1080 × 1920"
        case .reel: return "Offline 4-second MP4 · 1080 × 1920 @ 30fps"
        }
    }

    private var shareTitle: LocalizedStringKey {
        switch style {
        case .illustrated: return "Share illustrated card"
        case .tattoo: return thermalStencilMode ? "Share thermal stencil" : "Share tattoo stencil"
        case .pureInk: return "Share wallpaper"
        case .study: return "Share study card"
        case .reel: return isExportingReel ? "Rendering Reel…" : "Export 4s Reel (MP4)"
        }
    }

    private func startReelExport(_ glyph: Glyph) {
        reelTask?.cancel()
        reelError = nil
        isExportingReel = true
        reelProgress = 0
        let config = GlyphReelExporter.Configuration(
            glyph: glyph,
            isDark: cardTheme.appearance == .dark,
            includeAudio: reelIncludeAudio,
            watermark: !store.isUnlocked
        )
        reelTask = Task {
            do {
                let exporter = GlyphReelExporter()
                let url = try await exporter.exportMP4(config: config) { fraction in
                    Task { @MainActor in reelProgress = fraction }
                }
                isExportingReel = false
                shareItems = [url]
            } catch is CancellationError {
                isExportingReel = false
            } catch {
                isExportingReel = false
                reelError = error.localizedDescription
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            CapsuleSegmentedPicker(
                options: ShareStyle.allCases.map { CapsuleOption(value: $0, title: $0.title) },
                selection: $style,
                theme: shellTheme
            )
            switch style {
            case .pureInk:
                VStack(alignment: .leading, spacing: 10) {
                    CapsuleSegmentedPicker(
                        options: [
                            CapsuleOption(value: GlyphEra.oracle, title: "Oracle"),
                            CapsuleOption(value: GlyphEra.seal, title: "Seal"),
                            CapsuleOption(value: GlyphEra.modern, title: "Kai"),
                        ],
                        selection: $pureInkEra,
                        theme: shellTheme
                    )
                    Toggle("Lock Screen clock guide (preview only)", isOn: $showLockClockGuide)
                        .font(.caption.weight(.medium))
                        .tint(shellTheme.cinnabar)
                    Toggle("Red-on-white seal style", isOn: $sealRedOnWhite)
                        .font(.caption.weight(.medium))
                        .tint(shellTheme.cinnabar)
                    Toggle("2-Character Compound (Pro)", isOn: Binding(
                        get: { useCompound && store.isUnlocked },
                        set: { newVal in
                            if newVal && !store.isUnlocked {
                                showingPaywall = true
                            } else {
                                useCompound = newVal
                            }
                        }
                    ))
                    .font(.caption.weight(.medium))
                    .tint(shellTheme.cinnabar)
                    if useCompound && store.isUnlocked {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Self.compoundPresets, id: \.label) { preset in
                                    Button(preset.label) {
                                        glyphId = preset.first
                                        secondGlyphId = preset.second
                                        GlyphHaptics.shared.ratchet()
                                    }
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(shellTheme.card, in: Capsule())
                                    .overlay(Capsule().stroke(shellTheme.hairline, lineWidth: 0.5))
                                }
                            }
                        }
                    }
                    if !store.isUnlocked {
                        Button {
                            showingPaywall = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "lock.open.fill")
                                Text("Remove watermark with Pro")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(shellTheme.cinnabar)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            case .tattoo:
                tattooControls
            case .illustrated:
                Text("Illustration with the oracle colophon seal")
                    .font(.caption)
                    .foregroundStyle(shellTheme.inkSecondary)
            case .study:
                CapsuleSegmentedPicker(
                    options: [
                        CapsuleOption(value: false, title: "3:4"),
                        CapsuleOption(value: true, title: "9:16"),
                    ],
                    selection: $tall,
                    theme: shellTheme
                )
            case .reel:
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Include spoken pronunciation audio", isOn: $reelIncludeAudio)
                        .font(.caption.weight(.medium))
                        .tint(shellTheme.cinnabar)
                    if let reelError {
                        Text(reelError)
                            .font(.caption)
                            .foregroundStyle(shellTheme.cinnabar)
                    }
                    if isExportingReel {
                        Button("Cancel Export", role: .destructive) {
                            reelTask?.cancel()
                            isExportingReel = false
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
            CapsuleSegmentedPicker(
                options: BnInkTheme.all.map { CapsuleOption(value: $0, title: LocalizedStringKey($0.name)) },
                selection: $cardTheme,
                theme: shellTheme
            )
            Button {
                guard let glyph else { return }
                if style == .reel {
                    startReelExport(glyph)
                } else {
                    shareItems = [renderCard(glyph)]
                }
            } label: {
                HStack(spacing: 7) {
                    if isExportingReel {
                        ProgressView().tint(shellTheme.cinnabarButtonForeground)
                    } else {
                        Image(systemName: style == .reel ? "film" : "square.and.arrow.up")
                    }
                    Text(shareTitle)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(isExportingReel)
            .foregroundStyle(shellTheme.cinnabarButtonForeground)
            .background(shellTheme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))

            Text(exportCaption)
                .font(.caption2)
                .foregroundStyle(shellTheme.inkSecondary)
        }
    }
}

/// 胶囊分段选择器的选项模型。
private struct CapsuleOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: LocalizedStringKey
    var id: Value { value }
}

/// 与详情页字形/意象切换同语言的胶囊分段控件，替代菜单式 Picker。
private struct CapsuleSegmentedPicker<Value: Hashable>: View {
    let options: [CapsuleOption<Value>]
    @Binding var selection: Value
    let theme: BnInkTheme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isOn = selection == option.value
                Button {
                    guard !isOn else { return }
                    selection = option.value
                    GlyphHaptics.shared.ratchet()
                } label: {
                    Text(option.title)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isOn ? theme.background : theme.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? theme.ink : Color.clear, in: Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(theme.card, in: Capsule())
        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
    }
}

/// 原生系统分享面板（禁裸 ShareLink —— 会出现无关闭键的孤立白页）。
/// 通过 `completionWithItemsHandler` 只在真正完成分享时回调，取消不计数。
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    let onComplete: @MainActor @Sendable (Bool) -> Void

    init(items: [Any], onComplete: @escaping @MainActor @Sendable (Bool) -> Void = { _ in }) {
        self.items = items
        self.onComplete = onComplete
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        let onComplete = onComplete
        controller.completionWithItemsHandler = { _, completed, _, _ in
            Task { @MainActor in
                onComplete(completed)
            }
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
