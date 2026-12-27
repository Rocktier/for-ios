import SwiftUI
import AVFoundation
import CoreText
import UIKit
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

struct GlyphDetailView: View {
    let glyph: Glyph
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(StoreManager.self) private var store
    @AppStorage("boneandink.favorites") private var favoriteIDsRaw: String = ""
    @State private var position: Double = 0
    @State private var dragFraction: Double?
    @State private var isScrubbingTimeline = false
    @State private var speech = AVSpeechSynthesizer()
    @State private var speechDelegate: GlyphSpeechDelegate?
    @State private var audioPlayer: AVAudioPlayer?
    @State private var audioDelegate: GlyphAudioDelegate?
    @State private var isPlaying = false
    @State private var showArtwork = false
    /// 墨层透视（Ink X-Ray）：在 Artwork 模式下叠加真实甲骨/小篆矢量描线（0 = 纯水墨，1 = 完整透视）。
    @State private var xrayAmount: Double = 0.0
    @State private var shuowenExpanded = false
    @State private var linkedGlyph: Glyph?
    @State private var showingPaywall = false
    @State private var exportMode: ExportMode?
    // 换幕仪式：墨洗过场（淡入淡出 + 缩放），状态全在本地。
    @State private var stageOpacity: Double = 1
    @State private var stageScale: CGFloat = 1
    @State private var washProgress: CGFloat = 1
    private let limits = BnInkPlanLimits()

    /// 详情页直达的四种导出物。
    enum ExportMode: String, Identifiable {
        case card, wallpaper, tattoo, reel
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .card: return "Share Card"
            case .wallpaper: return "Pure Ink Wallpaper"
            case .tattoo: return "Tattoo Stencil"
            case .reel: return "4s Evolution Reel"
            }
        }
        var systemImage: String {
            switch self {
            case .card: return "square.and.arrow.up"
            case .wallpaper: return "photo"
            case .tattoo: return "hand.draw"
            case .reel: return "film"
            }
        }
        var shareStyle: ShareCardView.ShareStyle {
            switch self {
            case .card: return .illustrated
            case .wallpaper: return .pureInk
            case .tattoo: return .tattoo
            case .reel: return .reel
            }
        }
    }

    private var isFavorite: Bool {
        favoriteIDsRaw.split(separator: ",").contains(Substring(glyph.id))
    }

    private func toggleFavorite() {
        var list = favoriteIDsRaw.split(separator: ",").map(String.init)
        if let idx = list.firstIndex(of: glyph.id) {
            list.remove(at: idx)
        } else {
            list.append(glyph.id)
        }
        favoriteIDsRaw = list.joined(separator: ",")
        GlyphHaptics.shared.ratchet()
    }

    private func openLinkedGlyph(_ target: Glyph) {
        if limits.isUnlocked(glyph: target, proUnlocked: store.isUnlocked) {
            linkedGlyph = target
        } else {
            showingPaywall = true
        }
    }

    private var stages: [GlyphStage] { glyph.stages }

    private var lowerIndex: Int {
        guard !stages.isEmpty else { return 0 }
        return Int(min(max(position, 0), Double(stages.count - 1)).rounded(.down))
    }

    private var currentStage: GlyphStage? {
        stages.indices.contains(lowerIndex) ? stages[lowerIndex] : nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 12) {
                    stageCanvas
                    compactHeader
                    if artworkImage != nil {
                        artworkSwitch
                        if showArtwork {
                            inkXRaySlider
                        }
                    }
                }
                timeline
                insightCard
                formula
                poem
                relatedSection
                // 先读完字形、字源洞察、拆字与出处，再落到导出动作；导出不插断阅读流。
                exportActions
                tattooNote
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background {
            ZStack {
                theme.background.ignoresSafeArea()
                BnInkPaperGrain()
            }
        }
        .sheet(item: $exportMode) { mode in
            NavigationStack {
                ShareCardView(glyphs: glyphs, theme: theme, initialGlyph: glyph, initialStyle: mode.shareStyle)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { exportMode = nil }
                        }
                    }
            }
            .applyTheme(theme)
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
        .navigationDestination(item: $linkedGlyph) { target in
            GlyphDetailView(glyph: target, glyphs: glyphs, theme: $theme)
        }
        .onAppear { ReviewGate.recordGlyphViewed(glyph.id) }
        .onChange(of: lowerIndex) { _, _ in
            runStageRitual()
        }
        .navigationTitle(glyph.hanzi)
        .navigationBarTitleDisplayMode(.inline)
        // root tab 隐藏了导航栏，推入页必须显式要回来，否则标题和返回按钮一起消失。
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(isFavorite ? theme.cinnabar : theme.inkSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(isFavorite ? "Remove from saved" : "Save character")
            }
        }
    }

    /// 墨洗换幕：旧形随淡出收拢，新形自淡墨中舒展显现，并伴一声轻棘轮。
    private func runStageRitual() {
        guard !reduceMotion else { return }
        GlyphHaptics.shared.ratchet()
        withAnimation(.easeIn(duration: 0.14)) {
            stageOpacity = 0
            stageScale = 0.94
            washProgress = 0
        } completion: {
            withAnimation(.easeOut(duration: 0.45)) {
                stageOpacity = 1
                stageScale = 1
                washProgress = 1
            }
        }
    }

    /// 墨晕：朱砂圆心 + 墨色径向晕染，随 washProgress 0→1 扩散并淡出。
    private var stageWash: some View {
        ZStack {
            RadialGradient(
                colors: [theme.ink.opacity(0.30), theme.cinnabar.opacity(0.16), .clear],
                center: .center,
                startRadius: 2,
                endRadius: 140
            )
            .scaleEffect(0.55 + washProgress * 0.9)
            .opacity(1 - washProgress)
            Circle()
                .fill(theme.cinnabar.opacity(0.22))
                .frame(width: 60, height: 60)
                .scaleEffect(0.4 + washProgress * 2.2)
                .opacity(1 - washProgress)
        }
        .clipShape(RoundedRectangle(cornerRadius: BnInkRadius.card))
        .allowsHitTesting(false)
    }

    private var artworkImage: UIImage? {
        guard let name = glyph.artwork.imageName else { return nil }
        return UIImage(named: name)
    }

    /// 首屏紧凑字头：拼音（含全部多音读法）· 释义 + 简繁对照标签 + 发声钮。
    private var compactHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(glyph.pinyin) · \(glyph.meaning)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if glyph.traditional != glyph.hanzi || !glyph.pinyinAlt.isEmpty {
                    HStack(spacing: 8) {
                        if glyph.traditional != glyph.hanzi {
                            Text("Trad. \(glyph.traditional)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.cinnabar)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(theme.cinnabar.opacity(0.10), in: Capsule())
                        }
                        if !glyph.pinyinAlt.isEmpty {
                            Text("Alt: \(glyph.pinyinAlt.joined(separator: " · "))")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.celadon)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(theme.celadon.opacity(0.12), in: Capsule())
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            Button(action: speakGlyph) {
                HStack(spacing: 8) {
                    Image(systemName: isPlaying ? "speaker.wave.2.fill" : "speaker.wave.2")
                        .font(.subheadline.weight(.semibold))
                    ListenSpectrum(isPlaying: isPlaying)
                        .frame(width: 44)
                }
                .foregroundStyle(theme.celadon)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(theme.card, in: Capsule())
                .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Listen · \(glyph.pinyin)")
        }
        .frame(maxWidth: .infinity)
    }

    /// 字形／意象图常驻分段控件：放在米字格正下方，拇指区，切换即换整个舞台内容。
    private var artworkSwitch: some View {
        HStack(spacing: 4) {
            artworkSegment("Glyph", target: false, isOn: !showArtwork)
            artworkSegment("Artwork", target: true, isOn: showArtwork)
        }
        .padding(4)
        .background(theme.card, in: Capsule())
        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
        .frame(maxWidth: 220)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showArtwork)
    }

    private func artworkSegment(_ title: LocalizedStringKey, target: Bool, isOn: Bool) -> some View {
        Button {
            // 目标值显式传入 target，不再靠显示文案 "Artwork" 做分支——翻译后分支会失效。
            guard showArtwork != target else { return }
            showArtwork = target
            GlyphHaptics.shared.ratchet()
        } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isOn ? theme.background : theme.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? theme.ink : Color.clear, in: Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var inkXRaySlider: some View {
        HStack(spacing: 10) {
            Label("Ink X-Ray", systemImage: "viewfinder")
                .font(.caption.weight(.semibold))
                .foregroundStyle(xrayAmount > 0.05 ? theme.cinnabar : theme.inkSecondary)
            Slider(value: $xrayAmount, in: 0...1)
                .tint(theme.cinnabar)
                .accessibilityLabel("Ink X-Ray overlay")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .bnInkCardSurface(theme, cornerRadius: BnInkRadius.chip)
    }

    private var stageCanvas: some View {
        ZStack(alignment: .topTrailing) {
            // 背景层：4s 低频同心淡墨呼吸环，仅动背景，主字形与文字保持绝对静止。
            InkBreathingRings()
                .frame(maxWidth: 290)
                .aspectRatio(1, contentMode: .fit)

            Group {
                if showArtwork, let artworkImage {
                    ZStack {
                        Image(uiImage: artworkImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                            .opacity(1.0 - xrayAmount * 0.42)

                        // 墨层透视：从随包 Oracular / ShuowenSeal 字体提取真实 CoreText 矢量笔画路径，
                        // 随滑动以朱砂墨线浮现在水墨画意象之上（reduceMotion 下改纯透明度渐显）。
                        if xrayAmount > 0.02 {
                            let era = currentStage?.era ?? .oracle
                            let targetFont = fontName(for: era) ?? "Oracular"
                            let targetText = glyph.fontText(for: era)
                            GlyphVectorOutlineView(
                                text: targetText,
                                fontName: targetFont,
                                progress: reduceMotion ? 1.0 : xrayAmount,
                                opacity: reduceMotion ? xrayAmount : min(1, 0.25 + xrayAmount * 0.75),
                                strokeColor: theme.cinnabar
                            )
                            .padding(24)
                            .allowsHitTesting(false)
                        }
                    }
                } else {
                    GlyphPathCanvas(
                        stage: currentStage,
                        fallback: glyph.hanzi,
                        fontName: fontName(for: currentStage?.era),
                        fontText: glyph.fontText(for: currentStage?.era ?? .modern),
                        preferFont: true
                    )
                }
            }
            .frame(maxWidth: 290)
            .aspectRatio(1, contentMode: .fit)
            .opacity(stageOpacity)
            .scaleEffect(stageScale)

            stageWash
                .frame(maxWidth: 290)
                .aspectRatio(1, contentMode: .fit)

            // 甲骨阶段附一句白话意象，让字形自身的画意可读；其余时代不显示。
            if currentStage?.era == .oracle, let intent = glyph.intent, !showArtwork {
                Text(intent)
                    .font(.system(.caption, design: .serif, weight: .medium))
                    .italic()
                    .multilineTextAlignment(.center)
                    .foregroundStyle(theme.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(theme.background.opacity(0.8), in: Capsule())
                    .frame(maxWidth: 250, alignment: .center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 12)
                    .allowsHitTesting(false)
            }
        }
        .padding(16)
        .bnInkCardSurface(theme, cornerRadius: BnInkRadius.hero)
    }

    private var timeline: some View {
        VStack(spacing: 8) {
            // 三段时代标签拆成「时代名 / 年代」双行居中，SE 2（内容宽 303pt）上不再错位或挤压。
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    Button {
                        selectStage(index)
                    } label: {
                        VStack(spacing: 2) {
                            Text(Self.eraTitle(stage.era))
                                .font(.caption2.weight(index == lowerIndex ? .semibold : .regular))
                            Text(Self.eraPeriod(stage.era))
                                .font(.caption2)
                                .monospacedDigit()
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(index == lowerIndex ? theme.cinnabar : theme.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel(Text(LocalizedStringKey(stage.era.displayLabel)))
                    .accessibilityAddTraits(index == lowerIndex ? .isSelected : [])
                }
            }
            precisionRuler
            if let stage = currentStage {
                Text(stage.note)
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduceMotion ? nil : BnInkMotion.snappy, value: lowerIndex)
            }
        }
    }

    private static func eraTitle(_ era: GlyphEra) -> LocalizedStringKey {
        switch era {
        case .oracle: return "Oracle"
        case .seal: return "Seal"
        case .modern: return "Modern"
        }
    }

    private static func eraPeriod(_ era: GlyphEra) -> LocalizedStringKey {
        switch era {
        case .oracle: return "~1200 BCE"
        case .seal: return "~220 BCE"
        case .modern: return "Today"
        }
    }

    private func selectStage(_ index: Int) {
        let clamped = max(0, min(stages.count - 1, index))
        guard Double(clamped) != position else { return }
        if reduceMotion {
            position = Double(clamped)
        } else {
            withAnimation(BnInkMotion.snappy) {
                position = Double(clamped)
            }
        }
    }

    /// 释放已入库 80/80 的 `glyph.insight` 核心文化洞察，告别数据埋没。
    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ETYMOLOGY INSIGHT")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.cinnabar)
            Text(glyph.insight)
                .font(.subheadline)
                .foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
    }

    private var formula: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DECOMPOSITION")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            FlowLayout(spacing: 8) {
                ForEach(Array(glyph.formula.enumerated()), id: \.offset) { _, part in
                    if let target = glyphs.first(where: { $0.hanzi == part.hanzi && $0.id != glyph.id }) {
                        let unlocked = limits.isUnlocked(glyph: target, proUnlocked: store.isUnlocked)
                        Button {
                            openLinkedGlyph(target)
                        } label: {
                            HStack(spacing: 5) {
                                Text("\(part.hanzi) · \(part.meaning)")
                                Image(systemName: unlocked ? "arrow.up.right" : "lock.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(unlocked ? theme.celadon : theme.inkSecondary)
                            }
                            .font(.subheadline)
                            .foregroundStyle(theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(minHeight: 36)
                            .background(theme.card, in: Capsule())
                            .overlay(Capsule().stroke(theme.celadon.opacity(0.45), lineWidth: 0.75))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    } else {
                        Text("\(part.hanzi) · \(part.meaning)")
                            .font(.subheadline)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(theme.card, in: Capsule())
                            .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                    }
                }
            }
            if let sw = glyph.shuowen {
                DisclosureGroup(isExpanded: $shuowenExpanded) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(sw.text)
                            .font(.system(.subheadline, design: .serif))
                            .foregroundStyle(theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 12) {
                            Text("Radical: \(sw.radical)")
                            Text("Fanqie: \(sw.fanqie)")
                            Text(sw.liushuGloss)
                        }
                        .font(.caption2)
                        .foregroundStyle(theme.inkSecondary)
                    }
                    .padding(.top, 6)
                } label: {
                    HStack(spacing: 6) {
                        Text("SHUOWEN JIEZI · 121 CE")
                            .font(.caption2.weight(.semibold))
                            .tracking(1.1)
                            .foregroundStyle(theme.cinnabar)
                        Text("· \(sw.liushuGloss)")
                            .font(.caption2)
                            .foregroundStyle(theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .tint(theme.cinnabar)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .bnInkCardSurface(theme, cornerRadius: BnInkRadius.chip)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 关联字横向可点卡片，直连 `glyph.related` 中存在目录里的同源家族字。
    @ViewBuilder
    private var relatedSection: some View {
        let linked = glyph.related.compactMap { ch in
            glyphs.first { ($0.hanzi == ch || $0.traditional == ch) && $0.id != glyph.id }
        }
        if !linked.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("RELATED CHARACTERS")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(linked, id: \.id) { target in
                            let unlocked = limits.isUnlocked(glyph: target, proUnlocked: store.isUnlocked)
                            Button {
                                openLinkedGlyph(target)
                            } label: {
                                VStack(spacing: 4) {
                                    Text(target.hanzi)
                                        .font(.system(size: 26, weight: .light, design: .serif))
                                        .foregroundStyle(theme.ink)
                                    Text(target.meaning)
                                        .font(.caption2)
                                        .foregroundStyle(theme.inkSecondary)
                                        .lineLimit(1)
                                }
                                .frame(width: 78, height: 74)
                                .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
                                .overlay(alignment: .topTrailing) {
                                    if !unlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                            .foregroundStyle(theme.inkSecondary)
                                            .padding(6)
                                    }
                                }
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func fontName(for era: GlyphEra?) -> String? {
        switch era {
        case .oracle: return "Oracular"
        case .seal: return "ShuowenSeal-Regular"
        case .modern: return "BnInkKai"
        case nil: return nil
        }
    }

    /// 引文块要自己说明身份：80 条里既有唐诗，也有《论语》、《道德经》和两条现代谚语，
    /// 所以标题不能只写 POEM。
    private var poem: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CHINESE POEM OR SAYING")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            Text(glyph.poemEcho.chinese)
                .font(.system(.body, design: .serif))
                .foregroundStyle(theme.ink)
            Text(glyph.poemEcho.english)
                .font(.footnote)
                .foregroundStyle(theme.inkSecondary)
            Text(glyph.poemEcho.author)
                .font(.caption2)
                .foregroundStyle(theme.cinnabar)
            // 朗读入口只在首屏 compactHeader 保留一处：speakGlyph 只读本字字音，不读诗句，
            // 诗句区再放一枚同名按钮会让用户以为这里读的是引文。
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func speakGlyph() {
        // 只读当前页的汉字；诗词是另一条内容，不在字音按钮里混读。
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        let address = Bundle.main.url(forResource: "glyph_\(glyph.id)", withExtension: "m4a")
            ?? Bundle.main.url(forResource: "glyph_\(glyph.id)", withExtension: "m4a", subdirectory: "Audio")
        if let url = address, let player = try? AVAudioPlayer(contentsOf: url) {
            speech.delegate = nil
            speech.stopSpeaking(at: .immediate)
            audioPlayer?.delegate = nil
            audioPlayer?.stop()
            let delegate = GlyphAudioDelegate {
                self.isPlaying = false
            }
            player.delegate = delegate
            audioDelegate = delegate
            audioPlayer = player
            player.prepareToPlay()
            player.play()
            isPlaying = player.isPlaying
            return
        }
        isPlaying = false
        audioPlayer?.delegate = nil
        audioPlayer?.stop()
        speech.delegate = nil
        speech.stopSpeaking(at: .immediate)
        // 系统 TTS 没有播放器 delegate：用 AVSpeechSynthesizerDelegate 驱动 isPlaying 频谱。
        let delegate = GlyphSpeechDelegate(
            onStart: { self.isPlaying = true },
            onFinish: { self.isPlaying = false }
        )
        speechDelegate = delegate
        speech.delegate = delegate
        let utterance = AVSpeechUtterance(string: glyph.hanzi)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: "zh")
        utterance.rate = 0.35
        utterance.pitchMultiplier = 0.95
        // 与随包录音同一套呼吸空间：裸单字前后不留白，声调还没听完就结束了。
        utterance.preUtteranceDelay = 0.3
        utterance.postUtteranceDelay = 0.8
        speech.speak(utterance)
    }

    private var tattooNote: some View {
        DisclosureGroup {
            Text(glyph.tattooNote)
                .font(.footnote)
                .foregroundStyle(theme.inkSecondary)
                .padding(.top, 4)
        } label: {
            // 默认只有标题那几个字能点，整行其余部分与 20pt 高度都是死区。
            Text("Tattoo & Cultural Note")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
        }
        .foregroundStyle(theme.ink)
    }

    /// 底部操作区：看到字形即可直达产物，无需切 Tab 重新选字。
    /// 图标与文字用 HStack 显式排：Button 里的 `Label` 标题走 leading，两个副按钮会一左一右不对称。
    private var exportActions: some View {
        VStack(spacing: 10) {
            Button { exportMode = .card } label: {
                HStack(spacing: 7) {
                    Image(systemName: ExportMode.card.systemImage)
                    Text(ExportMode.card.title)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(theme.cinnabarButtonForeground)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.card))

            HStack(spacing: 10) {
                ForEach([ExportMode.wallpaper, .tattoo, .reel]) { mode in
                    Button { exportMode = mode } label: {
                        VStack(spacing: 5) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 14, weight: .medium))
                            Text(mode.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(theme.ink)
                    .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
                    .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(theme.hairline, lineWidth: 0.5))
                }
            }
        }
    }

    /// 可拖动/点选磁吸「金石游标刻度轨」（取代原生系统 Slider）：
    /// 44pt 触控热区 + 0.5pt 精密刻度 + 朱砂发光锚点，拖动时平滑跟手、松手临界阻尼磁吸落定。
    private var precisionRuler: some View {
        let count = stages.count
        let restingFraction: Double = count > 1
            ? min(max(position / Double(count - 1), 0), 1)
            : 0
        let activeFraction = dragFraction ?? restingFraction
        return GeometryReader { geo in
            let inset: CGFloat = 18
            let track = max(1, geo.size.width - inset * 2)
            let anchorX = inset + CGFloat(activeFraction) * track
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let midY = size.height / 2
                    // 极细基线连接两端主刻度
                    let baseline = CGRect(x: inset, y: midY - 0.25, width: track, height: 0.5)
                    context.fill(Path(baseline), with: .color(theme.hairline))
                    let intervals = max(count - 1, 1)
                    let subSteps = 8
                    let total = intervals * subSteps
                    for i in 0...total {
                        let f = CGFloat(i) / CGFloat(max(total, 1))
                        let x = inset + f * track
                        let major = i % subSteps == 0
                        let tickHeight: CGFloat = major ? 13 : 6
                        let rect = CGRect(
                            x: x - 0.35,
                            y: midY - tickHeight / 2,
                            width: major ? 1.0 : 0.5,
                            height: tickHeight
                        )
                        context.fill(
                            Path(rect),
                            with: .color(theme.inkSecondary.opacity(major ? 0.62 : 0.26))
                        )
                    }
                }
                Circle()
                    .fill(theme.cinnabar.opacity(isScrubbingTimeline ? 0.28 : 0.22))
                    .frame(width: isScrubbingTimeline ? 24 : 16, height: isScrubbingTimeline ? 24 : 16)
                    .position(x: anchorX, y: geo.size.height / 2)
                Circle()
                    .fill(theme.cinnabar)
                    .frame(width: isScrubbingTimeline ? 8 : 6, height: isScrubbingTimeline ? 8 : 6)
                    .shadow(color: theme.cinnabar.opacity(0.35), radius: 4, x: 0, y: 0)
                    .position(x: anchorX, y: geo.size.height / 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard count > 1 else { return }
                        if !isScrubbingTimeline {
                            if reduceMotion {
                                isScrubbingTimeline = true
                            } else {
                                withAnimation(BnInkMotion.snappy) { isScrubbingTimeline = true }
                            }
                        }
                        let raw = Double((value.location.x - inset) / track)
                        let clamped = min(max(raw, 0), 1)
                        dragFraction = clamped
                        let nearest = Int((clamped * Double(count - 1)).rounded())
                        if Double(nearest) != position {
                            position = Double(nearest)
                        }
                    }
                    .onEnded { _ in
                        if reduceMotion {
                            dragFraction = nil
                            isScrubbingTimeline = false
                        } else {
                            withAnimation(BnInkMotion.snappy) {
                                dragFraction = nil
                                isScrubbingTimeline = false
                            }
                        }
                    }
            )
            .animation(reduceMotion ? nil : BnInkMotion.snappy, value: lowerIndex)
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Script era timeline")
        .accessibilityValue(currentStage?.era.displayLabel ?? "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: selectStage(lowerIndex + 1)
            case .decrement: selectStage(lowerIndex - 1)
            @unknown default: break
            }
        }
    }
}

// MARK: - Listen 音频 delegate（播完/解码失败回调主线程）

/// 用 AVAudioPlayerDelegate 驱动 Listen 频谱起停，替代 150ms 轮询和 asyncAfter 竞态。
@MainActor
private final class GlyphAudioDelegate: NSObject, AVAudioPlayerDelegate {
    private let onFinish: @MainActor () -> Void

    init(onFinish: @escaping @MainActor () -> Void) {
        self.onFinish = onFinish
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.onFinish() }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in self.onFinish() }
    }
}

/// 系统 TTS 的 delegate：didStart 点亮频谱，didFinish / didCancel 熄灭。
@MainActor
private final class GlyphSpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    private let onStart: @MainActor () -> Void
    private let onFinish: @MainActor () -> Void

    init(onStart: @escaping @MainActor () -> Void, onFinish: @escaping @MainActor () -> Void) {
        self.onStart = onStart
        self.onFinish = onFinish
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onStart() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onFinish() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.onFinish() }
    }
}

// MARK: - 4s 低频同心淡墨呼吸环（仅装饰背景层，不参与主字形布局）

/// 4s 呼吸：三圈静态 `Circle` 走 GPU 透明度/缩放动画（2s easeInOut 往返 = 4s 周期），
/// 不再用 30fps `Canvas` 每秒重绘 30 次；`accessibilityReduceMotion` 时冻结在静态零点帧。
private struct InkBreathingRings: View {
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    private static let rings: [(factor: CGFloat, lineWidth: CGFloat)] = [
        (0.96, 0.5),
        (0.80, 0.75),
        (0.64, 0.5),
    ]

    var body: some View {
        GeometryReader { geo in
            let base = min(geo.size.width, geo.size.height) / 2
            let breath: Double = reduceMotion ? 0 : (breathing ? 1 : -1)
            let ringOpacity = 0.07 + 0.03 * breath          // 0.04 … 0.10
            let ringScale = CGFloat(1.0 + 0.015 * breath)
            ZStack {
                ForEach(Array(Self.rings.enumerated()), id: \.offset) { _, ring in
                    // 固定 frame，只对 GPU 合成的 scaleEffect / opacity 做动画，避免每帧重算布局。
                    Circle()
                        .stroke(theme.ink, lineWidth: ring.lineWidth)
                        .frame(width: base * 2 * ring.factor, height: base * 2 * ring.factor)
                        .scaleEffect(ringScale)
                        .opacity(ringOpacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear { startBreathing() }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                breathing = false
            } else {
                startBreathing()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func startBreathing() {
        guard !reduceMotion else { return }
        breathing = false
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            breathing = true
        }
    }
}

// MARK: - Listen 细墨线频谱波形（1.5pt 竖线 · 2pt 间距 · 居中 · 左亮右暗）

/// 仅当 `audioPlayer?.isPlaying` 为真时随 4s 正弦轻柔起伏；暂停或 reduceMotion 时为静态波形。
private struct ListenSpectrum: View {
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isPlaying: Bool

    var body: some View {
        let active = isPlaying && !reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !active)) { context in
            let t = active ? context.date.timeIntervalSinceReferenceDate : 0.0
            Canvas { context, size in
                let lineWidth: CGFloat = 1.5
                let spacing: CGFloat = 2.0
                let pitch = lineWidth + spacing
                let count = max(1, Int((size.width + spacing) / pitch))
                let totalWidth = CGFloat(count) * pitch - spacing
                let startX = (size.width - totalWidth) / 2
                let midY = size.height / 2
                let swing = sin(t * 2 * Double.pi / 4.0)
                for i in 0..<count {
                    let f = count > 1 ? Double(i) / Double(count - 1) : 0
                    let shape = 0.35 + 0.65 * abs(sin(Double(i) * 0.55 + 0.4))
                    // 起止归零：t = 0 时与静态波形完全一致，避免播放/暂停瞬间跳变。
                    let modulation = swing * sin(Double(i) * 0.22)
                    let rawHeight = 4.0 + 12.0 * shape + 5.0 * shape * modulation
                    let height = CGFloat(max(3.0, min(Double(size.height), rawHeight)))
                    let x = startX + CGFloat(i) * pitch
                    let rect = CGRect(x: x, y: midY - height / 2, width: lineWidth, height: height)
                    let lineOpacity = 0.85 - 0.70 * f          // 左亮 → 右暗
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: lineWidth / 2),
                        with: .color(theme.ink.opacity(lineOpacity))
                    )
                }
            }
        }
        .frame(maxWidth: 150)
        .frame(height: 22)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}


// MARK: - 胶囊流式换行（说文部件胶囊按宽度折行，重复部件仍按索引唯一）

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > bounds.width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// CoreText 真矢量描线层（Ink X-Ray）：用 `CTFontCreatePathForGlyph` 直接提取随包古字体路径并按进度描线。
private struct GlyphVectorOutlineView: View {
    let text: String
    let fontName: String
    let progress: Double
    let opacity: Double
    let strokeColor: Color

    var body: some View {
        GlyphOutlineShape(text: text, fontName: fontName)
            .trim(from: 0, to: CGFloat(max(0, min(1, progress))))
            .stroke(
                strokeColor.opacity(opacity),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
            )
    }
}

private struct GlyphOutlineShape: Shape {
    let text: String
    let fontName: String

    func path(in rect: CGRect) -> Path {
        guard let font = BoneFontRegistrar.makeFont(fontName, size: 120) else { return Path() }
        let units = Array(text.utf16)
        guard !units.isEmpty else { return Path() }
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count),
              let first = glyphs.first, first != 0,
              let cgPath = CTFontCreatePathForGlyph(font, first, nil) else {
            return Path()
        }
        let bbox = cgPath.boundingBoxOfPath
        guard bbox.width > 0, bbox.height > 0 else { return Path() }
        let scale = min(rect.width / bbox.width, rect.height / bbox.height) * 0.86
        var transform = CGAffineTransform.identity
        // CoreText 字形坐标 Y 轴向上，需翻转到 SwiftUI 坐标系并居中对齐。
        transform = transform.translatedBy(x: rect.midX, y: rect.midY)
        transform = transform.scaledBy(x: scale, y: -scale)
        transform = transform.translatedBy(x: -bbox.midX, y: -bbox.midY)
        if let fitted = cgPath.copy(using: &transform) {
            return Path(fitted)
        }
        return Path(cgPath)
    }
}
