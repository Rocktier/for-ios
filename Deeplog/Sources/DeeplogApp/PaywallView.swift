import SwiftUI
import DeeplogUI
import StoreKit

/// 付费墙（R2Q5 克制版）：价值主张 + 三条对比清单 + 价格按钮 + Restore + 试用细则。
/// 无倒计时、无促销横幅、无施压元素（无焦虑原则）。
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(StoreManager.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var purchasing = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Close"))
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                if app.sessions.isEmpty {
                    ZStack {
                        Circle().stroke(theme.accent.opacity(0.3), lineWidth: 8)
                        Circle()
                            .trim(from: 0, to: 0.7)
                            .stroke(theme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 64, height: 64)
                } else {
                    ZStack(alignment: .leading) {
                        HeatmapView(
                            data: app.heatmapPreview(days: 365),
                            accent: theme.accent,
                            days: 365,
                            animated: false
                        )
                        .frame(height: 7 * 9)
                        .drawingGroup()
                        .blur(radius: 3.5)
                        .mask(
                            LinearGradient(
                                colors: [.clear, Color(red: 0.08, green: 0.08, blue: 0.08).opacity(0.6), Color(red: 0.08, green: 0.08, blue: 0.08)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        HeatmapView(
                            data: app.heatmap(days: 30),
                            accent: theme.accent,
                            days: 30,
                            animated: false
                        )
                        .frame(height: 7 * 9)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.foreground.opacity(0.05))
                    )
                    .padding(.horizontal, 28)
                }
                Text("See your practice compound")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 14) {
                benefitRow(
                    icon: "folder.badge.plus",
                    title: "Unlimited projects",
                    detail: "Free: 1 active project"
                )
                benefitRow(
                    icon: "calendar",
                    title: "Full heatmap & history",
                    detail: "Free: 30-day heatmap · 14-day history"
                )
                benefitRow(
                    icon: "circle.dashed",
                    title: "Annual focus rings",
                    detail: "Free: 30-day window"
                )
                benefitRow(
                    icon: "square.and.arrow.up",
                    title: "CSV export & import",
                    detail: "Free: —"
                )
                benefitRow(
                    icon: "externaldrive",
                    title: "JSON backup & restore",
                    detail: "Free: —"
                )
                benefitRow(
                    icon: "waveform",
                    title: "Full soundscape mixing",
                    detail: "Free: Rain & Brown"
                )
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)

            Spacer()

            if store.canStartTrial {
                Button {
                    store.startTrial()
                    dismiss()
                } label: {
                    Text("Start 3-day free trial")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(PressableBorderedStyle(tint: theme.accentText))
                .padding(.horizontal, 28)
                .padding(.bottom, 10)
            }

            Button {
                purchasing = true
                Task {
                    do {
                        try await store.purchase()
                    } catch {
                        errorText = error.localizedDescription
                    }
                    purchasing = false
                }
            } label: {
                HStack {
                    if purchasing {
                        ProgressView().tint(theme.buttonText)
                    }
                    // 两段文案各自是完整句式（价格随商品加载与否在两支之间跳），
                    // 拆成 if/else 而不是运行时拼 key；英文输出与原来逐字一致。
                    Text(unlockTitle)
                        .font(.headline)
                        .foregroundStyle(theme.buttonText)
                }
                .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
            .padding(.horizontal, 28)
            .disabled(purchasing)
            // 文案随 product 加载与否在 "Unlock for ¥x" / "Unlock Deeplog Pro"
            // 之间跳，UI 测试只能靠 id 定位（PaywallTapUITests）
            .accessibilityIdentifier("paywall-buy")

            Button("Restore Purchases") {
                Task {
                    do {
                        try await store.restore()
                    } catch {
                        errorText = error.localizedDescription
                    }
                }
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .padding(.top, 12)

            // 试用中：一行小字告知剩余天数（决策点上的相关事实，不打断）
            if let daysLeft = store.trialDaysLeft {
                // 单复数拆成两句整句：原写法把 "day" + "s" 拼在 key 里，
                // 译文无法处理单复数，也没法重排语序。
                // 三元两支都显式标 LocalizedStringKey：一个纯字面量、一个带插值，
                // 留在裸字面量上会和 Text(String) 重载撞成歧义。
                Text(daysLeft == 1
                     ? LocalizedStringKey("Free trial — 1 day left")
                     : LocalizedStringKey("Free trial — \(daysLeft) days left"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }

            Text("3-day free trial · one-time purchase · yours forever")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(theme.background.ignoresSafeArea())
        .alert("Purchase failed", isPresented: .init(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .onChange(of: store.state) { _, newState in
            // 购买成功后自动关闭（试用到期→expired 不关，用户可能接着买）
            if newState == .purchased {
                dismiss()
            }
        }
    }

    /// 购买按钮标题：商品加载到就带价格（"Unlock for ¥xx"），否则用通用文案。
    private var unlockTitle: String {
        guard let product = store.product else {
            return String(localized: "Unlock Deeplog Pro")
        }
        return String(localized: "Unlock for \(product.displayPrice)")
    }

    // title / detail 收 LocalizedStringKey：Text(String) 是原文直出。
    private func benefitRow(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(theme.accentText)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
