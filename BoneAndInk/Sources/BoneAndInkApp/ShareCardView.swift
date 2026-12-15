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
    @State private var glyphId = "ming"
    @State private var tall = false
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
        .navigationTitle("Share")
        .sheet(isPresented: Binding(
            get: { !self.shareItems.isEmpty },
            set: { presented in if !presented { self.shareItems = [] } }
        )) {
            ActivityShareSheet(items: shareItems)
                .applyTheme(theme)
        }
    }

    private func card(for glyph: Glyph) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("Bone & Ink")
                    .font(.system(.caption, design: .serif))
                    .foregroundStyle(envTheme.inkSecondary)
                Spacer()
                Text("印")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(envTheme.cinnabar, in: RoundedRectangle(cornerRadius: 4))
            }
            Spacer()
            GlyphPathCanvas(stage: glyph.stage(for: .modern), fallback: glyph.hanzi)
                .frame(maxWidth: 180, maxHeight: 180)
            Text(glyph.hanzi)
                .font(.system(size: 34, weight: .light, design: .serif))
                .foregroundStyle(envTheme.ink)
            Text(glyph.formula.map(\.hanzi).joined(separator: " + ") + " → " + glyph.meaning)
                .font(.footnote)
                .foregroundStyle(envTheme.inkSecondary)
            Spacer()
        }
        .padding(20)
        .background(envTheme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(envTheme.hairline, lineWidth: 0.5))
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
            Picker("Aspect", selection: $tall) {
                Text("3:4").tag(false)
                Text("9:16").tag(true)
            }
            .pickerStyle(.menu)
            Picker("Theme", selection: $theme) {
                ForEach(BnInkTheme.all) { option in
                    Text(option.name).tag(option)
                }
            }
            .pickerStyle(.menu)
            Button {
                guard let glyph else { return }
                shareItems = [renderCard(glyph)]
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
