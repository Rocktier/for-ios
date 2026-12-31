import DeeplogCore
import DeeplogUI
import StoreKit
import SwiftUI

/// 情境化付费墙（2.0 升级）：按触发语境展示对应的真实价值首屏 + 对比清单 + 买断按钮 + Restore。
/// 无倒计时、无促销横幅、无施压元素（无焦虑原则）。
struct PaywallView: View {
    let context: AppModel.PaywallContext

    @Environment(AppModel.self) private var app
    @Environment(StoreManager.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var purchasing = false
    @State private var errorText: String?

    init(context: AppModel.PaywallContext = .fullHistory) {
        self.context = context
    }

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
                    .accessibilityIdentifier("paywall.close")
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Spacer(minLength: 8)

                contextHero
                    .padding(.horizontal, 28)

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
                        detail: "Free: Rain only"
                    )
                    benefitRow(
                        icon: "wind",
                        title: "Flow Drift evolution",
                        detail: "Pro: slow shift after 30 min of focus"
                    )
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)

                Spacer(minLength: 20)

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
                        Text(unlockTitle)
                            .font(.headline)
                            .foregroundStyle(theme.buttonText)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(PressableProminentStyle(tint: theme.accent, textColor: theme.buttonText))
                .padding(.horizontal, 28)
                .disabled(purchasing)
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

                if let daysLeft = store.trialDaysLeft {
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
        .onAppear {
            if context == .dayZero {
                AmbientSoundEngine.shared.startPreview()
            }
        }
        .onDisappear {
            AmbientSoundEngine.shared.stopPreview()
        }
        .alert("Purchase failed", isPresented: .init(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .onChange(of: store.state) { _, newState in
            if newState == .purchased {
                dismiss()
            }
        }
    }

    // MARK: - 情境化首屏（按 PaywallContext 差异化呈现真实价值）

    @ViewBuilder
    private var contextHero: some View {
        switch context {
        case .dayZero:
            dayZeroHero
        case .soundscape:
            soundscapeHero
        case .createProject:
            projectsHero
        case .fullHistory, .annualRing, .export:
            archiveHero
        }
    }

    /// `.dayZero` 首屏：开屏末页直出 15 秒 3 轨现场立体声试听 + 三订阅年费锚点。
    private var dayZeroHero: some View {
        let ambient = AmbientSoundEngine.shared
        return VStack(spacing: 12) {
            VStack(spacing: 12) {
                SpectrumWaveform(
                    accent: theme.accent,
                    isPlaying: ambient.isPreviewing,
                    animating: ambient.isPreviewing && !reduceMotion && !AmbientMotion.isUITesting,
                    energy: ambient.isPreviewing ? 0.74 : 0.35,
                    liveEnergyProvider: { ambient.liveAudioEnergy }
                )
                .frame(height: 48)

                Button {
                    if ambient.isPreviewing {
                        ambient.stopPreview()
                    } else {
                        ambient.startPreview()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: ambient.isPreviewing ? "stop.fill" : "play.fill")
                            .font(.caption.weight(.bold))
                        if ambient.isPreviewing {
                            Text("Listening · \(ambient.previewRemainingSeconds)s left")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                        } else {
                            Text("Preview 15s stereo mix")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(ambient.isPreviewing ? theme.buttonText : theme.accentText)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(
                        Capsule().fill(ambient.isPreviewing ? theme.accent : theme.accent.opacity(0.14))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("paywall-sound-preview")

                Text("Rain + Escapement + Fireplace · live stereo synthesis")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.foreground.opacity(0.05))
            )

            Text("One purchase replaces three subscriptions")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Opal, Endel & Session add up to $200+/yr. Yours forever, offline.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityIdentifier("paywall-hero-dayzero")
    }

    /// `.soundscape` 首屏：15 秒真实立体声实时试听（直接走 AmbientSoundEngine，3 轨预览）。
    private var soundscapeHero: some View {
        let ambient = AmbientSoundEngine.shared
        return VStack(spacing: 12) {
            VStack(spacing: 12) {
                SpectrumWaveform(
                    accent: theme.accent,
                    isPlaying: ambient.isPreviewing,
                    animating: ambient.isPreviewing && !reduceMotion && !AmbientMotion.isUITesting,
                    energy: ambient.isPreviewing ? 0.72 : 0.35,
                    liveEnergyProvider: { ambient.liveAudioEnergy }
                )
                .frame(height: 44)

                Button {
                    if ambient.isPreviewing {
                        ambient.stopPreview()
                    } else {
                        ambient.startPreview()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: ambient.isPreviewing ? "stop.fill" : "play.fill")
                            .font(.caption.weight(.bold))
                        if ambient.isPreviewing {
                            Text("Listening · \(ambient.previewRemainingSeconds)s left")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                        } else {
                            Text("Preview 15s stereo mix")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(ambient.isPreviewing ? theme.buttonText : theme.accentText)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .background(
                        Capsule().fill(ambient.isPreviewing ? theme.accent : theme.accent.opacity(0.14))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("paywall-sound-preview")

                Text("Rain + Escapement + Fireplace · live stereo synthesis")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.foreground.opacity(0.05))
            )

            Text("Real-time soundscapes built for deep work")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .accessibilityIdentifier("paywall-hero-soundscape")
    }

    /// `.createProject` 首屏：无上限项目 + 独立表盘配色预览。
    private var projectsHero: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ForEach(ProjectAccent.allCases, id: \.self) { swatch in
                    let dial = swatch.dialColor(for: theme)
                    ZStack {
                        Circle()
                            .stroke(dial.opacity(0.24), lineWidth: 4)
                        Circle()
                            .trim(from: 0, to: 0.72)
                            .stroke(dial, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Circle()
                            .fill(dial)
                            .frame(width: 6, height: 6)
                    }
                    .frame(width: 40, height: 40)
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.foreground.opacity(0.05))
            )

            Text("Every craft gets its own dial")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .accessibilityIdentifier("paywall-hero-projects")
    }

    /// `.fullHistory` / `.annualRing` / `.export` 首屏：半模糊用户真实全史年轮 + 诚实资产统计。
    private var archiveHero: some View {
        let year = Calendar.current.component(.year, from: app.now)
        let fullDays = app.annualRingDays(for: year)
        let allHours = app.projects.reduce(0.0) { $0 + app.totalHours(of: $1) }
        let allActiveDays = Aggregation.activeDays(sessions: app.sessions, calendar: .current, now: app.now)
        return VStack(spacing: 12) {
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
                ZStack {
                    AnnualRingCanvas(days: fullDays, accent: theme.accent, lineWidth: 2.2)
                        .frame(width: 148, height: 148)
                        .drawingGroup()
                        .blur(radius: 3.0)
                    VStack(spacing: 2) {
                        Text(Format.naturalDuration(hours: allHours))
                            .font(.headline.weight(.semibold))
                            .monospacedDigit()
                        Text("\(allActiveDays) days")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.foreground.opacity(0.05))
                )
            }

            if !app.sessions.isEmpty {
                Text("Own your complete archive forever")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text("You've logged \(Format.naturalDuration(hours: allHours)) across \(allActiveDays) days.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("See your practice compound")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityIdentifier("paywall-hero-archive")
    }

    private var unlockTitle: String {
        guard let product = store.product else {
            return String(localized: "Unlock Deeplog Pro")
        }
        return String(localized: "Unlock for \(product.displayPrice)")
    }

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
