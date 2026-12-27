import SwiftUI
import BoneAndInkCore
import BoneAndInkUI

/// 屏 4（下半）：买断墙。本阶段只做真实数据预览与 UI；
/// StoreKit 2 商品拉取（10s 硬超时、IAP 与版本同单）在 Dispatch 4 接入，
/// 当前不写任何本地解锁标记——严守「无订阅 / 无本地暗门」红线。
struct PaywallView: View {
    let glyphs: [Glyph]
    @Environment(\.bnInkTheme) private var theme
    @Environment(StoreManager.self) private var store
    @State private var showingError = false
    @State private var purchasing = false
    @Environment(\.dismiss) private var dismiss
    @State private var showAll = false

    private var buyButtonLabel: LocalizedStringKey {
        if let price = store.product?.displayPrice {
            return "\(price) — Buy Once"
        }
        return "Buy Once"
    }

    private let benefits: [LocalizedStringKey] = [
        "All 80 characters, three eras each",
        "An ink-wash illustration for every character",
        "Watermark-free full-screen iPhone wallpapers",
        "Shuowen sources and oracle intent notes, character by character"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Bone & Ink Pro")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(theme.ink)

                glyphGrid

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(benefits.indices, id: \.self) { index in
                        Label(benefits[index], systemImage: "checkmark")
                            .font(.subheadline)
                            .foregroundStyle(theme.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    guard !purchasing else { return }
                    purchasing = true
                    Task {
                        await store.purchase()
                        purchasing = false
                        if store.lastError != nil { showingError = true }
                        if store.isUnlocked { dismiss() }
                    }
                } label: {
                    HStack(spacing: 10) {
                        if purchasing { ProgressView().tint(theme.cinnabarButtonForeground) }
                        Text(buyButtonLabel)
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(purchasing)
                .opacity(purchasing ? 0.75 : 1)
                .foregroundStyle(theme.cinnabarButtonForeground)
                .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))

                Button("Restore Purchase") {
                    Task {
                        await store.restore()
                        if store.lastError != nil { showingError = true }
                        if store.isUnlocked { dismiss() }
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.cinnabar)
                .frame(minHeight: 44)
                .contentShape(Rectangle())

                Button("Maybe later") { dismiss() }
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())

                Text("80 curated characters at launch · expanding free with future updates")
                    .font(.caption2)
                    .foregroundStyle(theme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .background(theme.background.ignoresSafeArea())
        // showingError 之前只写不读：购买失败时界面毫无反应，用户只会反复点按钮。
        .alert("Nothing was charged", isPresented: $showingError) {
            Button("Try again", role: .cancel) {}
            Button("Restore") {
                Task {
                    await store.restore()
                    if store.isUnlocked { dismiss() }
                }
            }
        } message: {
            Text("The App Store did not complete the purchase. You can try again or restore a previous purchase.")
        }
    }

    private var glyphGrid: some View {
        // SE 2 上 10 列只有 ~25.7pt/列；8 列给到 ~33pt/字。
        // 锁态不再压 opacity（0.6 只有 2.69:1 / 3.40:1），改不透明 inkSecondary + 底色/描边区分。
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 8)
        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(glyphs, id: \.id) { glyph in
                    let unlocked = glyph.free || showAll
                    Text(glyph.hanzi)
                        .font(.system(size: 16, weight: .light, design: .serif))
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(unlocked ? theme.card : theme.background)
                        .foregroundStyle(unlocked ? theme.ink : theme.inkSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: BnInkRadius.chip)
                                .stroke(unlocked ? Color.clear : theme.hairline, lineWidth: 0.5)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.chip))
                }
            }
            Button(showAll ? "Show locked preview" : "Show full 80 preview") { showAll.toggle() }
                .font(.caption2)
                .foregroundStyle(theme.celadon)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .padding(12)
        .background(theme.card.opacity(0.4), in: RoundedRectangle(cornerRadius: BnInkRadius.card))
    }
}
