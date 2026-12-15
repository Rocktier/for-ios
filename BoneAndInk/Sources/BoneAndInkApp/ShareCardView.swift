import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkUI

/// 屏 4（上半）：宣纸印章诗卡预览。Dispatch 2 只做预览与原生分享文字，
/// 高清图片导出/3D 视差留待 Phase 3（需 Snapshot 渲染与实体印章资源）。
struct ShareCardView: View {
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(\.bnInkTheme) private var envTheme
    private enum ShareStyle: String, CaseIterable, Identifiable {
        case card
        case pureInk
        var id: String { rawValue }
        var title: String { self == .card ? "Card" : "Pure Ink" }
    }

    @State private var glyphId = "ming"
    @State private var tall = false
    @State private var style: ShareStyle = .card
    @State private var shareItems: [Any] = []

    private var glyph: Glyph? { glyphs.first { $0.id == glyphId } ?? glyphs.first }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let glyph {
                    card(for: glyph)
                        .frame(maxWidth: 320)
                        .aspectRatio(tall ? 9.0 / 16.0 : 3.0 / 4.0, contentMode: .fit)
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
        if style == .pureInk {
            pureInkWallpaper(for: glyph)
        } else {
            glyphCard(for: glyph)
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
                        fontText: stage.era == .oracle ? glyph.traditional : glyph.hanzi,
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
        let size = CGSize(width: 360, height: tall ? 640 : 480)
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
            if style == .pureInk {
                Text("9:16 Pure Ink Wallpaper")
                    .font(.caption)
                    .foregroundStyle(envTheme.inkSecondary)
            } else {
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
                Label("Share character card", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(.white)
            .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: 12))

            Text("High-resolution PNG · 3:4 or 9:16")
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
