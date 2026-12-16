import SwiftUI
import AVFoundation
import UIKit
import BoneAndInkCore
import BoneAndInkUI

struct GlyphDetailView: View {
    let glyph: Glyph
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position: Double = 0
    @State private var tilt: CGSize = .zero
    private let haptics = GlyphHaptics()
    @State private var speech = AVSpeechSynthesizer()
    @State private var audioPlayer: AVAudioPlayer?
    @State private var showArtwork = false

    private var stages: [GlyphStage] { glyph.stages }

    private var lowerIndex: Int {
        guard !stages.isEmpty else { return 0 }
        return Int(min(max(position, 0), Double(stages.count - 1)).rounded(.down))
    }

    private var currentStage: GlyphStage? {
        stages.indices.contains(lowerIndex) ? stages[lowerIndex] : nil
    }

    private var morphPath: String? {
        guard stages.count > 1, lowerIndex < stages.count - 1 else { return nil }
        let fraction = position - Double(lowerIndex)
        return GlyphMorph.path(from: stages[lowerIndex], to: stages[lowerIndex + 1], progress: fraction)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                stageCanvas
                timeline
                formula
                poem
                tattooNote
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(theme.background.ignoresSafeArea())
        .onAppear { ReviewGate.recordGlyphViewed(glyph.id) }
        .navigationTitle(glyph.hanzi)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var artworkImage: UIImage? {
        guard let name = glyph.artwork.imageName else { return nil }
        return UIImage(named: name)
    }

    private var stageCanvas: some View {
        ZStack(alignment: .topTrailing) {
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
                        pathOverride: morphPath,
                        fallback: glyph.hanzi,
                        fontName: fontName(for: currentStage?.era),
                        fontText: currentStage?.era == .oracle ? glyph.traditional : glyph.hanzi,
                        preferFont: currentStage?.era == .oracle || currentStage?.era == .seal
                    )
                }
            }
            .frame(maxWidth: 290)
            .aspectRatio(1, contentMode: .fit)

            if artworkImage != nil {
                Button { showArtwork.toggle() } label: {
                    Text(showArtwork ? "Glyph" : "Artwork")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(theme.card.opacity(0.92), in: Capsule())
                        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                }
                .buttonStyle(PressScaleButtonStyle())
                .padding(10)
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
                    let next = Int(newValue.rounded())
                    if next != self.lowerIndex && !self.reduceMotion { self.haptics.ratchet() }
                    self.position = Double(next)
                }
            ), in: 0...Double(max(0, stages.count - 1)), step: 1)
            .tint(theme.cinnabar)
            if let stage = currentStage {
                Text(stage.note)
                    .font(.footnote)
                    .foregroundStyle(theme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: lowerIndex)
            }
        }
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
        default: return nil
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
            Button(action: speakGlyph) {
                Label("Listen · \(glyph.pinyin)", systemImage: "speaker.wave.2")
                    .font(.subheadline)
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
            return
        }
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: glyph.hanzi)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: "zh")
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.95
        speech.speak(utterance)
    }

    private var tattooNote: some View {
        DisclosureGroup("Tattoo & Cultural Note") {
            Text(glyph.tattooNote)
                .font(.footnote)
                .foregroundStyle(theme.inkSecondary)
                .padding(.top, 4)
        }
        .foregroundStyle(theme.ink)
    }
}
