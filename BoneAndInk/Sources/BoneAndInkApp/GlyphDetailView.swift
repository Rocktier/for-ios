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
    @State private var tilt: CGSize = .zero
    @State private var speech = AVSpeechSynthesizer()
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var showArtwork = false
    @State private var exportMode: ExportMode?
    // 换幕仪式：墨洗过场（淡入淡出 + 模糊 + 缩放），状态全在本地。
    @State private var stageOpacity: Double = 1
    @State private var stageScale: CGFloat = 1
    @State private var stageBlur: CGFloat = 0
    @State private var washProgress: CGFloat = 1

    /// 详情页直达的三种导出物（见 HANDOFF §20：分享是看到某字后的瞬时下游动作）。
    enum ExportMode: String, Identifiable {
        case card, wallpaper, tattoo
        var id: String { rawValue }
        var shareStyle: ShareCardView.ShareStyle {
            switch self {
            case .card: return .card
            case .wallpaper: return .pureInk
            case .tattoo: return .tattoo
            }
        }
        var title: String {
            switch self {
            case .card: return "Share Card"
            case .wallpaper: return "Pure Ink Wallpaper"
            case .tattoo: return "Tattoo Reference"
            }
        }
        var systemImage: String {
            switch self {
            case .card: return "square.and.arrow.up"
            case .wallpaper: return "photo"
            case .tattoo: return "hand.draw"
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
                shuowenBlock
                formula
                poem
                tattooNote
                exportActions
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { exportMode = .card } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share character")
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
        .task { @MainActor in
            // 轮询 AVAudioPlayer 播放状态，驱动 Listen 细墨线频谱的起停。
            while !Task.isCancelled {
                let playing = audioPlayer?.isPlaying ?? false
                if playing != isPlaying { isPlaying = playing }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
        .onChange(of: lowerIndex) { _, _ in
            runStageRitual()
        }
        .navigationTitle(glyph.hanzi)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 墨洗换幕：旧形随淡出+轻模糊收拢，新形自淡墨中舒展显现，并伴一声轻棘轮。
    private func runStageRitual() {
        guard !reduceMotion else { return }
        GlyphHaptics.shared.ratchet()
        withAnimation(.easeIn(duration: 0.14)) {
            stageOpacity = 0
            stageScale = 0.94
            stageBlur = 6
            washProgress = 0
        } completion: {
            withAnimation(.easeOut(duration: 0.45)) {
                stageOpacity = 1
                stageScale = 1
                stageBlur = 0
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
                .blur(radius: 6 + washProgress * 14)
                .opacity(1 - washProgress)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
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
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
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
            .blur(radius: stageBlur)

            stageWash
                .frame(maxWidth: 290)
                .aspectRatio(1, contentMode: .fit)

            // 甲骨阶段附一句白话意象，让字形自身的画意可读；其余时代不显示。
            if currentStage?.era == .oracle, let intent = glyph.intent, !showArtwork {
                Text(intent)
                    .font(.system(size: 11, weight: .medium, design: .serif))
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
        .background(theme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(theme.hairline, lineWidth: 0.5))
        .rotation3DEffect(.degrees(reduceMotion ? 0 : -tilt.height / 18), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : tilt.width / 18), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .gesture(
            DragGesture()
                .onChanged { value in
                    guard !reduceMotion else { return }
                    tilt = CGSize(
                        width: max(-90, min(90, value.translation.width)),
                        height: max(-90, min(90, value.translation.height))
                    )
                }
                .onEnded { _ in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.72)) {
                        tilt = .zero
                    }
                }
        )
    }

    private var timeline: some View {
        VStack(spacing: 10) {
            HStack {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, stage in
                    Text(stage.era.displayLabel)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(index == lowerIndex ? theme.cinnabar : theme.inkSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            Slider(value: Binding(
                get: { self.position },
                set: { newValue in
                    // 棘轮反馈与墨洗换幕统一由 onChange(of: lowerIndex) 触发，避免重复震动。
                    let next = Int(newValue.rounded())
                    self.position = Double(next)
                }
            ), in: 0...Double(max(0, stages.count - 1)), step: 1)
            .tint(theme.cinnabar)
            precisionRuler
            if let stage = currentStage {
                Text(stage.note)
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: lowerIndex)
            }
        }
    }

    /// 《说文解字》著录块（shuowen.org，Apache-2.0）：只显示英文读者用得上的三项——
    /// 六书、部首、正体字头。文言原文与反切不显示：初学者读不懂，等于没有信息（HANDOFF §30）。
    /// 无条目（如 朝）时整块不出现。
    @ViewBuilder
    private var shuowenBlock: some View {
        if let sw = glyph.shuowen {
            VStack(alignment: .leading, spacing: 10) {
                Text("SHUOWEN · 121 CE")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)
                Text("The first dictionary to break this character down.")
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    sealTag(sw.liushuGloss, accent: true)
                    sealTag("Radical \(sw.radical)")
                    sealTag("Old form \(sw.headword)")
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.hairline, lineWidth: 0.5))
        }
    }

    private func sealTag(_ text: String, accent: Bool = false) -> some View {
        Text(text)
            .font(.caption2.weight(accent ? .semibold : .regular))
            .foregroundStyle(accent ? theme.cinnabar : theme.inkSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(accent ? theme.cinnabar.opacity(0.10) : theme.background.opacity(0.55), in: Capsule())
            .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
    }

    private var formula: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DECOMPOSITION")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            HStack(spacing: 8) {
                ForEach(glyph.formula, id: \.hanzi) { part in
                    Text("\(part.hanzi) · \(part.meaning)")
                        .font(.subheadline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.card, in: Capsule())
                        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                }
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

    private var poem: some View {
        VStack(alignment: .leading, spacing: 8) {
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
        if let url = Bundle.main.url(forResource: "glyph_\(glyph.id)", withExtension: "m4a")
            ?? Bundle.main.url(forResource: "glyph_\(glyph.id)", withExtension: "m4a", subdirectory: "Audio"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            speech.stopSpeaking(at: .immediate)
            audioPlayer?.stop()
            audioPlayer = player
            player.prepareToPlay()
            player.play()
            isPlaying = player.isPlaying
            return
        }
        isPlaying = false
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: glyph.hanzi)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: "zh")
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.95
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
    private var exportActions: some View {
        VStack(spacing: 10) {
            Button { exportMode = .card } label: {
                Label(ExportMode.card.title, systemImage: ExportMode.card.systemImage)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(.white)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 10) {
                ForEach([ExportMode.wallpaper, .tattoo]) { mode in
                    Button { exportMode = mode } label: {
                        Label(mode.title, systemImage: mode.systemImage)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .foregroundStyle(theme.ink)
                    .background(theme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.hairline, lineWidth: 0.5))
                }
            }
        }
    }

    /// 精密刻度标尺：0.5pt 短竖线 + 朱砂发光锚点（3pt 核 + 10pt 0.25 光晕）。
    private var precisionRuler: some View {
        let count = stages.count
        let fraction: Double = count > 1
            ? min(max(position / Double(count - 1), 0), 1)
            : 0
        return GeometryReader { geo in
            let inset: CGFloat = 14
            let track = max(0, geo.size.width - inset * 2)
            let anchorX = inset + CGFloat(fraction) * track
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let intervals = max(count - 1, 1)
                    let subSteps = 8
                    let total = intervals * subSteps
                    for i in 0...total {
                        let f = CGFloat(i) / CGFloat(max(total, 1))
                        let x = inset + f * track
                        let major = i % subSteps == 0
                        let tickHeight: CGFloat = major ? 8 : 4
                        let rect = CGRect(
                            x: x - 0.25,
                            y: (size.height - tickHeight) / 2,
                            width: 0.5,
                            height: tickHeight
                        )
                        context.fill(
                            Path(rect),
                            with: .color(theme.inkSecondary.opacity(major ? 0.5 : 0.25))
                        )
                    }
                }
                Circle()
                    .fill(theme.cinnabar.opacity(0.25))
                    .frame(width: 10, height: 10)
                    .position(x: anchorX, y: geo.size.height / 2)
                Circle()
                    .fill(theme.cinnabar)
                    .frame(width: 3, height: 3)
                    .position(x: anchorX, y: geo.size.height / 2)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: lowerIndex)
        }
        .frame(height: 14)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
