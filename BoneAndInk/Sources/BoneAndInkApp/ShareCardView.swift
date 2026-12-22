import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkUI

/// 导出工作台：插画分享卡 / 学习笔记卡 / 满屏 Pure Ink 壁纸 / 纹身模板稿，`ImageRenderer` @3x 出图后走原生分享面板。
/// 由 `GlyphDetailView` 以 sheet 呼出并带入当前汉字（见 HANDOFF §20）。
struct ShareCardView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(\.bnInkTheme) private var envTheme
    @Environment(StoreManager.self) private var store
    enum ShareStyle: String, CaseIterable, Identifiable {
        case illustrated
        case study
        case pureInk
        case tattoo
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .illustrated: return "Illustrated"
            case .study: return "Study"
            case .pureInk: return "Pure Ink"
            case .tattoo: return "Stencil"
            }
        }
    }

    @State private var glyphId: String
    @State private var tall = false
    @State private var style: ShareStyle
    @State private var shareItems: [Any] = []
    @State private var tattooEra: GlyphEra = .oracle
    @State private var zoom: CGFloat = 1.0

    /// 由详情页呼出时带入当前字与目标样式；工作台不传，仍从插画卡开始。
    init(
        glyphs: [Glyph],
        theme: Binding<BnInkTheme>,
        initialGlyph: Glyph? = nil,
        initialStyle: ShareStyle = .illustrated
    ) {
        self.glyphs = glyphs
        self._theme = theme
        _glyphId = State(initialValue: initialGlyph?.id ?? "ming")
        _style = State(initialValue: initialStyle)
    }

    private var glyph: Glyph? { glyphs.first { $0.id == glyphId } ?? glyphs.first }

    private var previewAspect: CGFloat {
        switch style {
        case .illustrated: return 2.0 / 3.0   // 与插画 1024×1536 同比例：满幅零裁切
        case .tattoo: return 4.0 / 5.0
        case .pureInk: return 1320.0 / 2868.0   // 满屏 iPhone 屏幕比例，与壁纸裁切一致
        case .study: return tall ? 9.0 / 16.0 : 3.0 / 4.0
        }
    }

    /// 壁纸卡是手机形的 2.17:1，不限高就会把 Share 按钮推出首屏；其余卡按比例走。
    private var previewMaxHeight: CGFloat {
        style == .pureInk ? 420 : .infinity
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
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(envTheme.background.ignoresSafeArea())
        .sheet(isPresented: Binding(
            get: { !self.shareItems.isEmpty },
            set: { presented in if !presented { self.shareItems = [] } }
        )) {
            ActivityShareSheet(items: shareItems)
                .applyTheme(theme)
        }
    }

    @ViewBuilder
    private func card(for glyph: Glyph) -> some View {
        switch style {
        case .illustrated: illustratedCard(for: glyph)
        case .study: studyCard(for: glyph)
        case .pureInk: pureInkWallpaper(for: glyph)
        case .tattoo: tattooPreview(for: glyph)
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
                envTheme.background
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
                oracleMark(for: glyph)
                Spacer(minLength: 0)
                footnote(for: glyph)
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card, style: .continuous).stroke(envTheme.hairline, lineWidth: 0.5))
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
                .foregroundStyle(envTheme.ink)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(envTheme.card.opacity(0.88), in: Capsule())
    }

    /// 甲骨形压在插画上：米白墨圈托底，否则笔画和画里的山石水纹糊在一起。
    private func oracleMark(for glyph: Glyph) -> some View {
        ZStack {
            Circle()
                .fill(envTheme.background.opacity(0.86))
            Circle()
                .stroke(envTheme.cinnabar.opacity(0.55), lineWidth: 0.75)
                .padding(3)
            GlyphPathCanvas(
                stage: glyph.stage(for: .oracle),
                fallback: glyph.hanzi,
                lineWidth: 1.6,
                fontName: fontName(for: .oracle),
                fontText: glyph.fontText(for: .oracle),
                preferFont: true,
                foreground: envTheme.ink
            )
            .padding(20)
        }
        .frame(width: 150, height: 150)
        .shadow(color: envTheme.ink.opacity(0.18), radius: 10, y: 4)
    }

    private func footnote(for glyph: Glyph) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(glyph.hanzi)
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .foregroundStyle(envTheme.ink)
                VStack(alignment: .leading, spacing: 1) {
                    Text(glyph.pinyin)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(envTheme.cinnabar)
                    Text(glyph.meaning)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(envTheme.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            if let intent = glyph.intent {
                Text(intent)
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .foregroundStyle(envTheme.inkSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle()
                .fill(envTheme.hairline)
                .frame(height: 0.5)
            evolutionStrip(for: glyph)
        }
        .padding(14)
        .background(envTheme.card.opacity(0.94), in: RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous).stroke(envTheme.hairline, lineWidth: 0.5))
    }

    // MARK: - 纹身模板稿（Tattoo & Seal Studio）

    /// 纸上 stencil：纹身师要的是线稿与位置，不是被渲染的皮肤。
    /// 旧版给三档 Light/Medium/Deep 肤色再画一条填色手臂，等于让用户在 App 里选种族。
    private func tattooPreview(for glyph: Glyph) -> some View {
        ZStack {
            envTheme.card
            stencilPlacement
                .allowsHitTesting(false)

            VStack(spacing: 8) {
                Text("TATTOO & SEAL STENCIL")
                    .font(.system(size: 8, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(envTheme.inkSecondary)
                Spacer(minLength: 0)
                tattooGlyph(for: glyph)
                    .frame(width: 186, height: 186)
                    .scaleEffect(zoom)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Text(glyph.hanzi)
                        .font(.system(size: 10, weight: .semibold, design: .serif))
                        .foregroundStyle(envTheme.cinnabarButtonForeground)
                        .frame(width: 20, height: 20)
                        .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
                    Text("\(glyph.pinyin) · \(glyph.meaning)")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(envTheme.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text("BONE & INK")
                        .font(.system(size: 7, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(envTheme.inkSecondary)
                }
                .padding(.horizontal, 2)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    /// 前臂 placement 只用发丝线勾形：给尺寸与位置参照，不带任何肤色。
    private var stencilPlacement: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.42, style: .continuous)
                    .stroke(envTheme.ink.opacity(0.10), lineWidth: 0.75)
                    .frame(width: w * 0.66, height: h * 1.14)
                    .rotationEffect(.degrees(-7))

                Path { path in
                    path.move(to: CGPoint(x: w * 0.22, y: h * 0.78))
                    path.addQuadCurve(
                        to: CGPoint(x: w * 0.78, y: h * 0.82),
                        control: CGPoint(x: w * 0.5, y: h * 0.75)
                    )
                }
                .stroke(envTheme.ink.opacity(0.08), style: StrokeStyle(lineWidth: 0.75, lineCap: .round))
            }
            .frame(width: w, height: h)
        }
    }

    private func tattooGlyph(for glyph: Glyph) -> some View {
        GlyphPathCanvas(
            stage: glyph.stage(for: tattooEra),
            fallback: glyph.hanzi,
            lineWidth: 2.0,
            fontName: fontName(for: tattooEra),
            fontText: glyph.fontText(for: tattooEra),
            preferFont: true,
            foreground: envTheme.ink
        )
    }

    private var tattooControls: some View {
        VStack(spacing: 12) {
            Picker("Era", selection: $tattooEra) {
                Text("Oracle").tag(GlyphEra.oracle)
                Text("Seal").tag(GlyphEra.seal)
                Text("Modern").tag(GlyphEra.modern)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 10) {
                Image(systemName: "minus.magnifyingglass")
                    .foregroundStyle(envTheme.inkSecondary)
                Slider(value: $zoom, in: 0.75...1.5)
                    .tint(envTheme.cinnabar)
                    .accessibilityLabel("Glyph size")
                Image(systemName: "plus.magnifyingglass")
                    .foregroundStyle(envTheme.inkSecondary)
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
                foreground: envTheme.ink
            )
                .frame(maxWidth: 160, maxHeight: 160)

            Text("\(glyph.pinyin) · \(glyph.meaning)")
                .font(.caption.weight(.medium))
                .foregroundStyle(envTheme.inkSecondary)

            Text(glyph.formula.map(\.hanzi).joined(separator: " + ") + " → " + glyph.meaning)
                .font(.footnote)
                .foregroundStyle(envTheme.inkSecondary)
                .lineLimit(1)

            evolutionStrip(for: glyph)

            if let intent = glyph.intent {
                Text(intent)
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .italic()
                    .multilineTextAlignment(.center)
                    .foregroundStyle(envTheme.inkSecondary)
                    .lineLimit(2)
            }

            if let sw = glyph.shuowen {
                HStack(alignment: .top, spacing: 6) {
                    Text(sw.liushuGloss)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(envTheme.cinnabarButtonForeground)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(envTheme.cinnabar, in: Capsule())
                    // 不写「old form 川」：79 条字头里 20 条是繁体或异体（云→雲、星→曟），
                    // 用今字充作古形只会误导，古形本来就有上方的篆形可看。
                    Text("Shuowen Jiezi, 121 CE")
                        .font(.system(size: 10, design: .serif))
                        .foregroundStyle(envTheme.inkSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(20)
        .background(envTheme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(envTheme.hairline, lineWidth: 0.5))
    }

    private func pureInkWallpaper(for glyph: Glyph) -> some View {
        ZStack {
            envTheme.background
            RadialGradient(
                colors: [envTheme.ink.opacity(0.09), envTheme.cinnabar.opacity(0.05), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 620
            )
            VStack(spacing: 12) {
                Spacer()
                Text(glyph.hanzi)
                    .font(.system(size: 210, weight: .light, design: .serif))
                    .foregroundStyle(envTheme.ink)
                    .minimumScaleFactor(0.5)
                Text(glyph.pinyin)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(envTheme.cinnabar)
                Text(glyph.meaning)
                    .font(.subheadline)
                    .foregroundStyle(envTheme.inkSecondary)
                Spacer()
                // Pro 权益之一：满屏 Pure Ink 壁纸无角标导出；免费层保留克制印章署名。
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
                            .foregroundStyle(envTheme.inkSecondary)
                        Spacer()
                        Text(bnInkSlogan)
                            .font(.system(size: 7, weight: .medium))
                            .foregroundStyle(envTheme.inkSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var brandLockup: some View {
        HStack(spacing: 9) {
            Image("BrandMark")
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip, style: .continuous).stroke(envTheme.hairline, lineWidth: 0.5))

            VStack(alignment: .leading, spacing: 1) {
                Text("BONE & INK")
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(envTheme.ink)
                Text(bnInkSlogan)
                    .font(.system(size: 7, weight: .medium))
                    .tracking(0.3)
                    .foregroundStyle(envTheme.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer()
            Text("3,000 YEARS")
                .font(.system(size: 7, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(envTheme.cinnabar)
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
                        foreground: envTheme.ink
                    )
                    .frame(width: 30, height: 30)
                    Text(eraShort(stage.era))
                        .font(.system(size: 7, weight: .medium))
                        .tracking(0.4)
                        .foregroundStyle(envTheme.inkSecondary)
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

    private func eraShort(_ era: GlyphEra) -> String {
        switch era {
        case .oracle: return "ORACLE"
        case .seal: return "SEAL"
        case .modern: return "MODERN"
        }
    }

    /// 导出像素尺寸：Illustrated 取 340×510 @3 = 1020×1530，和插画原生分辨率同档，不上采样。
    /// Pure Ink 取 440×956 @3 = 1320×2868，即 16 Pro Max / 17 Pro Max 的原生点尺寸：
    /// 全面屏 iPhone 是 2.17:1，出 9:16 要么上下留黑边要么左右被裁掉 18%。
    private var exportSize: CGSize {
        switch style {
        case .illustrated: return CGSize(width: 340, height: 510)
        case .tattoo: return CGSize(width: 360, height: 450)
        case .pureInk: return CGSize(width: 440, height: 956)
        case .study: return CGSize(width: 360, height: tall ? 640 : 480)
        }
    }

    @MainActor
    private func renderCard(_ glyph: Glyph) -> UIImage {
        let size = exportSize
        let content = card(for: glyph)
            .environment(\.bnInkTheme, envTheme)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage ?? UIImage()
    }

    private var exportCaption: LocalizedStringKey {
        switch style {
        case .illustrated: return "High-resolution PNG · 1020 × 1530 (2:3)"
        case .tattoo: return "High-resolution PNG · 1080 × 1350 (4:5)"
        case .pureInk: return "High-resolution PNG · 1320 × 2868 (full-screen iPhone)"
        case .study: return "High-resolution PNG · 1080 × 1440 or 1080 × 1920"
        }
    }

    private var shareTitle: LocalizedStringKey {
        switch style {
        case .illustrated: return "Share illustrated card"
        case .tattoo: return "Share tattoo stencil"
        case .pureInk: return "Share wallpaper"
        case .study: return "Share study card"
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Style", selection: $style) {
                ForEach(ShareStyle.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            switch style {
            case .pureInk:
                Text("Full-Screen Pure Ink Wallpaper")
                    .font(.caption)
                    .foregroundStyle(envTheme.inkSecondary)
            case .tattoo:
                tattooControls
            case .illustrated:
                Text("Illustration with the oracle form laid over it")
                    .font(.caption)
                    .foregroundStyle(envTheme.inkSecondary)
            case .study:
                Picker("Aspect", selection: $tall) {
                    Text("3:4").tag(false)
                    Text("9:16").tag(true)
                }
                .pickerStyle(.menu)
            }
            Picker("Theme", selection: $theme) {
                ForEach(BnInkTheme.all) { option in
                    Text(option.name).tag(option)
                }
            }
            .pickerStyle(.menu)
            Button {
                guard let glyph else { return }
                shareItems = [renderCard(glyph)]
                ReviewGate.recordShare()
            } label: {
                // 不用 Label：Button 里的 Label 标题按 leading 排，宽帧下整组会偏左。
                HStack(spacing: 7) {
                    Image(systemName: "square.and.arrow.up")
                    Text(shareTitle)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(envTheme.cinnabarButtonForeground)
            .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))

            Text(exportCaption)
                .font(.caption2)
                .foregroundStyle(envTheme.inkSecondary)
        }
    }
}

/// 原生系统分享面板（禁裸 ShareLink —— 会出现无关闭键的孤立白页）。
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
