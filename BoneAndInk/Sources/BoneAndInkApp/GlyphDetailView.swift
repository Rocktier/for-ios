import SwiftUI
import AVFoundation
import UIKit
import BoneAndInkCore
import BoneAndInkUI

struct GlyphDetailView: View {
    let glyph: Glyph
    let glyphs: [Glyph]
    @Binding var theme: BnInkTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position: Double = 0
    @State private var dragFraction: Double?
    @State private var isScrubbingTimeline = false
    @State private var tiltX: CGFloat = 0
    @State private var speech = AVSpeechSynthesizer()
    @State private var audioPlayer: AVAudioPlayer?
    @State private var audioDelegate: GlyphAudioDelegate?
    @State private var isPlaying = false
    @State private var showArtwork = false
    @State private var exportMode: ExportMode?
    // 换幕仪式：墨洗过场（淡入淡出 + 缩放），状态全在本地。
    @State private var stageOpacity: Double = 1
    @State private var stageScale: CGFloat = 1
    @State private var washProgress: CGFloat = 1

    /// 详情页直达的三种导出物（见 HANDOFF §20：分享是看到某字后的瞬时下游动作）。
    enum ExportMode: String, Identifiable {
        case card, wallpaper, tattoo
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .card: return "Share Card"
            case .wallpaper: return "Pure Ink Wallpaper"
            case .tattoo: return "Tattoo Stencil"
            }
        }
        var systemImage: String {
            switch self {
            case .card: return "square.and.arrow.up"
            case .wallpaper: return "photo"
            case .tattoo: return "hand.draw"
            }
        }
        /// 按钮写着什么，工作台就打开什么样式；三个入口都落插画卡等于让前两个按钮撒谎。
        var shareStyle: ShareCardView.ShareStyle {
            switch self {
            case .card: return .illustrated
            case .wallpaper: return .pureInk
            case .tattoo: return .tattoo
            }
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
                    if artworkImage != nil {
                        artworkSwitch
                    }
                }
                timeline
                // 导出紧跟舞台：看到字形的此刻就是产物的下游动作，别压到六屏阅读内容之后。
                exportActions
                formula
                poem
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
                ShareCardView(glyphs: glyphs, theme: $theme, initialGlyph: glyph, initialStyle: mode.shareStyle)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { exportMode = nil }
                        }
                    }
            }
            .applyTheme(theme)
        }
        .onAppear { ReviewGate.recordGlyphViewed(glyph.id) }
        .onChange(of: lowerIndex) { _, _ in
            runStageRitual()
        }
        .navigationTitle(glyph.hanzi)
        .navigationBarTitleDisplayMode(.inline)
        // root tab 隐藏了导航栏，推入页必须显式要回来，否则标题和返回按钮一起消失。
        .toolbar(.visible, for: .navigationBar)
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

    /// 字形／意象图常驻分段控件：放在米字格正下方，拇指区，切换即换整个舞台内容。
    private var artworkSwitch: some View {
        HStack(spacing: 4) {
            artworkSegment("Glyph", isOn: !showArtwork)
            artworkSegment("Artwork", isOn: showArtwork)
        }
        .padding(4)
        .background(theme.card, in: Capsule())
        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
        .frame(maxWidth: 220)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showArtwork)
    }

    private func artworkSegment(_ title: String, isOn: Bool) -> some View {
        Button {
            // isOn 是「这段是否已选中」，不是要点成的目标值：Artwork 段未选中时 isOn 也是 false，
            // 拿它当目标值会让第一次点击直接自杀（build 12 真机即「Artwork 点不动」）。
            let next = (title == "Artwork")
            guard showArtwork != next else { return }
            showArtwork = next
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

    private var stageCanvas: some View {
        ZStack(alignment: .topTrailing) {
            // 背景层：4s 低频同心淡墨呼吸环，仅动背景，主字形与文字保持绝对静止。
            InkBreathingRings()
                .frame(maxWidth: 290)
                .aspectRatio(1, contentMode: .fit)

            Group {
                if showArtwork, let artworkImage {
                    Image(uiImage: artworkImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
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
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tiltX / 18), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .gesture(
            // 只认横向主导的拖动：纵向必须留给 ScrollView，否则滚页面会把整块舞台带歪。
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    guard !reduceMotion, abs(value.translation.width) > abs(value.translation.height) else { return }
                    tiltX = max(-90, min(90, value.translation.width))
                }
                .onEnded { _ in
                    withAnimation(reduceMotion ? nil : BnInkMotion.ritual) {
                        tiltX = 0
                    }
                }
        )
    }

    private var timeline: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    Button {
                        selectStage(index)
                    } label: {
                        Text(LocalizedStringKey(stage.era.displayLabel))
                            .font(.caption2.weight(index == lowerIndex ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(index == lowerIndex ? theme.cinnabar : theme.inkSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressScaleButtonStyle())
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

    /// 说文来源压成 DECOMPOSITION 底下的一行注记：三颗胶囊看着能点、其实点不动，
    /// 而「Old form 川」用的是今字（79 条字头里 20 条是繁体/异体），交代不了任何东西。
    /// 完整来源与授权在 设置 → About。
    private var formula: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DECOMPOSITION")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            FlowLayout(spacing: 8) {
                ForEach(Array(glyph.formula.enumerated()), id: \.offset) { _, part in
                    Text("\(part.hanzi) · \(part.meaning)")
                        .font(.subheadline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.card, in: Capsule())
                        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                }
            }
            if let sw = glyph.shuowen {
                Text("\(sw.liushuGloss) · recorded in the Shuowen Jiezi, 121 CE")
                    .font(.caption2.italic())
                    .foregroundStyle(theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            // 频谱是「正在读」的指示器，和朗读按钮同一行同一点击区：整行 ≥44pt。
            Button(action: speakGlyph) {
                HStack(spacing: 12) {
                    Label("Listen · \(glyph.pinyin)", systemImage: "speaker.wave.2")
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    ListenSpectrum(isPlaying: isPlaying)
                }
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(theme.celadon)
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
        speech.stopSpeaking(at: .immediate)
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
                ForEach([ExportMode.wallpaper, .tattoo]) { mode in
                    Button { exportMode = mode } label: {
                        VStack(spacing: 5) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 14, weight: .medium))
                            Text(mode.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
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

// MARK: - 4s 低频同心淡墨呼吸环（仅装饰背景层，不参与主字形布局）

/// 4s 正弦呼吸（`sin(t · 2π / 4)`），透明度 0.04–0.10，无 spring 过冲；
/// `accessibilityReduceMotion` 时暂停时间线并冻结在正弦零点静态帧。
private struct InkBreathingRings: View {
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
            let breath = sin(phase * 2 * Double.pi / 4.0)
            let ringOpacity = 0.07 + 0.03 * breath          // 0.04 … 0.10
            let ringScale = 1.0 + 0.015 * breath
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let base = min(size.width, size.height) / 2
                let rings: [(factor: CGFloat, lineWidth: CGFloat)] = [
                    (0.96, 0.5),
                    (0.80, 0.75),
                    (0.64, 0.5),
                ]
                for ring in rings {
                    let radius = base * ring.factor * CGFloat(ringScale)
                    let rect = CGRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(theme.ink.opacity(ringOpacity)),
                        lineWidth: ring.lineWidth
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
