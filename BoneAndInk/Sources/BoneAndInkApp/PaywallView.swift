import SwiftUI
import BoneAndInkCore
import BoneAndInkUI

/// 屏 4（下半）：买断墙。本阶段只做真实数据预览与 UI；
/// StoreKit 2 商品拉取（10s 硬超时、IAP 与版本同单）在 Dispatch 4 接入，
/// 当前不写任何本地解锁标记——严守「无订阅 / 无本地暗门」红线。
struct PaywallView: View {
    let glyphs: [Glyph]
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var showAll = false

    private let benefits = [
        "80 curated characters at launch",
        "Radical family maps & every era",
        "High-resolution, watermark-free cards"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Bone & Ink Pro")
                    .font(.system(.title2, weight: .semibold, design: .serif))
                    .foregroundStyle(theme.ink)

                glyphGrid

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(benefits, id: \.self) { benefit in
                        Label(benefit, systemImage: "checkmark")
                            .font(.subheadline)
                            .foregroundStyle(theme.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    // Dispatch 4: StoreKit 2 purchase(com.rocktier.boneandink.pro)
                } label: {
                    Text("$7.99 — Buy Once")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(PressScaleButtonStyle())
                .foregroundStyle(.white)
                .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: 12))

                Button("Maybe later") { dismiss() }
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)

                Text("80 curated characters at launch · expanding free with future updates")
                    .font(.caption2)
                    .foregroundStyle(theme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .background(theme.background.ignoresSafeArea())
    }

    private var glyphGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 10)
        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(glyphs, id: \.id) { glyph in
                    Text(glyph.hanzi)
                        .font(.system(size: 16, weight: .light, design: .serif))
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background(glyph.free || showAll ? theme.card : theme.background)
                        .foregroundStyle(glyph.free || showAll ? theme.ink : theme.inkSecondary.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            Button(showAll ? "Show locked preview" : "Show full 80 preview") { showAll.toggle() }
                .font(.caption2)
                .foregroundStyle(theme.celadon)
        }
        .padding(12)
        .background(theme.card.opacity(0.4), in: RoundedRectangle(cornerRadius: 12))
    }
}
