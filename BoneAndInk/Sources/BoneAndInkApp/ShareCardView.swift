import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkUI

/// 导出工作台：宣纸印章诗卡 / 9:16 Pure Ink 壁纸 / 纹身参考图，`ImageRenderer` @3x 出图后走原生分享面板。
/// 由 `GlyphDetailView` 以 sheet 呼出并带入当前汉字（见 HANDOFF §20）。
struct ShareCardView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(\.bnInkTheme) private var envTheme
    @Environment(StoreManager.self) private var store
    enum ShareStyle: String, CaseIterable, Identifiable {
        case card
        case pureInk
        case tattoo
        var id: String { rawValue }
        var title: String {
            switch self {
            case .card: return "Card"
            case .pureInk: return "Pure Ink"
            case .tattoo: return "Tattoo"
            }
        }
    }

    private enum SkinTone: String, CaseIterable, Identifiable {
        case light, medium, deep
        var id: String { rawValue }
        var title: String {
            switch self {
            case .light: return "Light"
            case .medium: return "Medium"
            case .deep: return "Deep"
            }
        }
        var base: Color {
            switch self {
            case .light: return Color(hex: 0xEAC6A8)
            case .medium: return Color(hex: 0xC28A5F)
            case .deep: return Color(hex: 0x855232)
            }
        }
        var highlight: Color {
            switch self {
            case .light: return Color(hex: 0xF8E0CC)
            case .medium: return Color(hex: 0xDBA87E)
            case .deep: return Color(hex: 0xA46E4A)
            }
        }
        var shade: Color {
            switch self {
            case .light: return Color(hex: 0xC1936F)
            case .medium: return Color(hex: 0x94603C)
            case .deep: return Color(hex: 0x5A341F)
            }
        }
    }

    @State private var glyphId: String
    @State private var tall = false
    @State private var style: ShareStyle
    @State private var shareItems: [Any] = []
    @State private var skin: SkinTone = .light
    @State private var tattooEra: GlyphEra = .oracle
    @State private var zoom: CGFloat = 1.0

    /// 由详情页呼出时带入当前字与目标样式；根页调用时沿用默认值。
    init(
        glyphs: [Glyph],
        theme: Binding<BnInkTheme>,
        initialGlyph: Glyph? = nil,
        initialStyle: ShareStyle? = nil
    ) {
        self.glyphs = glyphs
        self._theme = theme
        _glyphId = State(initialValue: initialGlyph?.id ?? "ming")
        _style = State(initialValue: initialStyle ?? .card)
    }

    private var glyph: Glyph? { glyphs.first { $0.id == glyphId } ?? glyphs.first }

    private var previewAspect: CGFloat {
        if style == .tattoo { return 4.0 / 5.0 }
        return tall ? 9.0 / 16.0 : 3.0 / 4.0
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let glyph {
                    card(for: glyph)
                        .frame(maxWidth: 320)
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
        case .pureInk: pureInkWallpaper(for: glyph)
        case .tattoo: tattooPreview(for: glyph)
        case .card: glyphCard(for: glyph)
        }
    }

    // MARK: - 纹身与印章工作台（Tattoo & Seal Studio）

    private func tattooPreview(for glyph: Glyph) -> some View {
        ZStack {
            LinearGradient(
                colors: [skin.highlight, skin.base, skin.shade],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            forearmBackdrop
                .allowsHitTesting(false)

            VStack(spacing: 8) {
                Text("TATTOO & SEAL STUDIO")
                    .font(.system(size: 8, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(skin.shade.opacity(0.85))
                Spacer(minLength: 0)
                tattooGlyph(for: glyph)
                    .frame(width: 186, height: 186)
                    .scaleEffect(zoom)
                    .environment(\.colorScheme, .light)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Text(glyph.hanzi)
                        .font(.system(size: 10, weight: .semibold, design: .serif))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text("\(glyph.pinyin) · \(glyph.meaning)")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(skin.shade.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text("BONE & INK")
                        .font(.system(size: 7, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(skin.shade.opacity(0.8))
                }
                .padding(.horizontal, 2)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    /// 极简前臂/手腕底景：一条带高光与阴影的圆柱体 + 两道腕褶线，不依赖外部插画。
    private var forearmBackdrop: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.44, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [skin.highlight.opacity(0.95), skin.base, skin.shade.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: w * 0.7, height: h * 1.16)
                    .rotationEffect(.degrees(-7))
                    .blur(radius: 0.4)

                Ellipse()
                    .fill(skin.highlight.opacity(0.4))
                    .frame(width: w * 0.26, height: h * 0.24)
                    .blur(radius: 18)
                    .offset(x: -w * 0.15, y: -h * 0.16)

                Path { path in
                    path.move(to: CGPoint(x: w * 0.2, y: h * 0.77))
                    path.addQuadCurve(
                        to: CGPoint(x: w * 0.8, y: h * 0.81),
                        control: CGPoint(x: w * 0.5, y: h * 0.74)
                    )
                    path.move(to: CGPoint(x: w * 0.24, y: h * 0.84))
                    path.addQuadCurve(
                        to: CGPoint(x: w * 0.76, y: h * 0.88),
                        control: CGPoint(x: w * 0.5, y: h * 0.82)
                    )
                }
                .stroke(skin.shade.opacity(0.38), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                .blur(radius: 0.6)
            }
            .frame(width: w, height: h)
        }
    }

    @ViewBuilder
    private func tattooGlyph(for glyph: Glyph) -> some View {
        switch tattooEra {
        case .oracle:
            GlyphPathCanvas(
                stage: glyph.stage(for: .oracle),
                fallback: glyph.hanzi,
                lineWidth: 2.0,
                fontName: "Oracular",
                fontText: glyph.fontText(for: .oracle),
                preferFont: true
            )
        case .seal:
            GlyphPathCanvas(
                stage: glyph.stage(for: .seal),
                fallback: glyph.hanzi,
                lineWidth: 2.0,
                fontName: "ShuowenSeal-Regular",
                fontText: glyph.hanzi,
                preferFont: true
            )
        case .modern:
            GlyphPathCanvas(
                stage: nil,
                fallback: glyph.hanzi,
                lineWidth: 2.0,
                fontName: nil,
                fontText: nil,
                preferFont: false
            )
        }
    }

    private var tattooControls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                ForEach(SkinTone.allCases) { tone in
                    Button {
                        skin = tone
                    } label: {
                        VStack(spacing: 4) {
                            Circle()
                                .fill(tone.base)
                                .frame(width: 30, height: 30)
                                .overlay(Circle().stroke(envTheme.hairline, lineWidth: 0.5))
                                .overlay(
                                    Circle()
                                        .stroke(envTheme.cinnabar, lineWidth: 2)
                                        .padding(-4)
                                        .opacity(skin == tone ? 1 : 0)
                                )
                            Text(tone.title)
                                .font(.caption2)
                                .foregroundStyle(skin == tone ? envTheme.cinnabar : envTheme.inkSecondary)
                        }
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("\(tone.title) skin tone")
                    .accessibilityAddTraits(skin == tone ? .isSelected : [])
                }
                Spacer(minLength: 0)
                Text("SKIN TONE")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(envTheme.inkSecondary)
            }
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

    private func glyphCard(for glyph: Glyph) -> some View {
        VStack(spacing: 10) {
            brandLockup

            Spacer(minLength: 4)

            GlyphPathCanvas(stage: glyph.stage(for: .modern), fallback: glyph.hanzi)
                .frame(maxWidth: 160, maxHeight: 160)

            Text(glyph.hanzi)
                .font(.system(size: 34, weight: .light, design: .serif))
                .foregroundStyle(envTheme.ink)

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
                    Text(sw.liushu)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(envTheme.cinnabar, in: Capsule())
                    Text("《说文》\(sw.text)")
                        .font(.system(size: 10, design: .serif))
                        .foregroundStyle(envTheme.inkSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(20)
        .background(envTheme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(envTheme.hairline, lineWidth: 0.5))
    }

    private func pureInkWallpaper(for glyph: Glyph) -> some View {
        ZStack {
            envTheme.background
            RadialGradient(
                colors: [envTheme.ink.opacity(0.09), envTheme.cinnabar.opacity(0.05), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 420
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
                // Pro 权益之一：9:16 Pure Ink 壁纸无角标导出；免费层保留克制印章署名。
                if !store.isUnlocked {
                    HStack(spacing: 6) {
                        Image("BrandMark")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 16, height: 16)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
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
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(envTheme.hairline, lineWidth: 0.5))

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
                        preferFont: stage.era == .oracle || stage.era == .seal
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
        default: return nil
        }
    }

    private func eraShort(_ era: GlyphEra) -> String {
        switch era {
        case .oracle: return "ORACLE"
        case .seal: return "SEAL"
        case .modern: return "MODERN"
        }
    }

    @MainActor
    private func renderCard(_ glyph: Glyph) -> UIImage {
        let size: CGSize = style == .tattoo
            ? CGSize(width: 360, height: 450)
            : CGSize(width: 360, height: tall ? 640 : 480)
        let content = card(for: glyph)
            .environment(\.bnInkTheme, envTheme)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        return renderer.uiImage ?? UIImage()
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Style", selection: $style) {
                ForEach(ShareStyle.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            switch style {
            case .pureInk:
                Text("9:16 Pure Ink Wallpaper")
                    .font(.caption)
                    .foregroundStyle(envTheme.inkSecondary)
            case .tattoo:
                tattooControls
            case .card:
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
                Label(style == .tattoo ? "Share tattoo preview" : "Share character card", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(.white)
            .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: 12))

            Text(style == .tattoo ? "High-resolution PNG · 4:5 preview" : "High-resolution PNG · 3:4 or 9:16")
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
