import SwiftUI
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

/// Fullscreen "hold the phone up" card. This is the last metre of the trip:
/// the driver or a passer-by reads the Chinese name and address without the
/// traveller having to pronounce anything.
struct TaxiCardView: View {
    let place: Place
    @Environment(\.dismiss) private var dismiss
    @StateObject private var speaker = SpeechSpeaker()
    @State private var copied = false
    @State private var previousBrightness: CGFloat?

    private var chineseName: String { place.nameZh?.isEmpty == false ? place.nameZh! : place.name }
    /// 地址里有没有汉字：包里的 40 条 address 目前全是英文路名，这条决定
    /// 语音念什么、以及卡片要不要说明「这是给你看的英文」。
    private var hasChineseAddress: Bool { Self.containsChinese(place.address) }
    private var copyText: String {
        [chineseName, place.address]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    static func containsChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                HStack {
                    Text("SHOW YOUR DRIVER")
                        .font(DesignSystem.Typeface.overline)
                        .tracking(1.8)
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }

                Spacer(minLength: 0)

                // Deliberately fixed display sizes: the point of this screen is
                // to be legible from a metre away, not to reflow like body copy.
                Text(chineseName)
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.3)
                    .fixedSize(horizontal: false, vertical: true)

                if place.nameZh?.isEmpty == false {
                    Text(place.name)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()
                    .overlay(.white.opacity(0.2))

                // 有中文地址时这一行才是司机要看的；没有时英文照旧显示，但把话说明白，
                // 别让旅客举着一行司机读不懂的路名以为已经传达清楚了。
                Text(place.address)
                    .font(.system(size: hasChineseAddress ? 34 : 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !hasChineseAddress {
                    Text("This address is in English — for the driver, use the Chinese name above.")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.6))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let metro = place.metro, !metro.isEmpty {
                    Text(metro)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer(minLength: 0)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(["请打表", "请不要绕路", "请靠边停车", "可以扫码支付"], id: \.self) { phrase in
                            Button {
                                speaker.speak(phrase)
                            } label: {
                                Text(phrase)
                                    .font(.system(size: 16, weight: .semibold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(.white.opacity(0.12)))
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: DesignSystem.Space.sm) {
                    Button {
                        // 只把含汉字的片段交给 zh-CN 语音：念英文路名时它会逐字母
                        // 拼读，司机听不懂，旅客还以为是发音功能坏了。
                        speaker.speak(
                            [chineseName, hasChineseAddress ? place.address : nil]
                                .compactMap { $0 }
                                .filter { Self.containsChinese($0) }
                                .joined(separator: "，")
                        )
                    } label: {
                        Label("Speak", systemImage: "speaker.wave.2.fill")
                            .font(DesignSystem.Typeface.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Capsule().fill(.white))
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)

                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = copyText
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        #endif
                        copied = true
                        Task {
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                            copied = false
                        }
                    } label: {
                        Label(copied ? "Copied ✓" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(DesignSystem.Typeface.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Capsule().stroke(.white.opacity(0.4), lineWidth: 1))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DesignSystem.Space.lg)
            .padding(.vertical, DesignSystem.Space.md)
        }
        .onAppear {
            ReviewGate.recordTaxiCardUsed()
            #if canImport(UIKit)
            previousBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1.0
            #endif
        }
        .onDisappear {
            #if canImport(UIKit)
            if let previousBrightness { UIScreen.main.brightness = previousBrightness }
            #endif
        }
    }
}

/// Small wrapper so the synthesizer's lifetime follows the card. Shared by the
/// taxi card and the Survival SOS救命卡; both voices ship with iOS, so speech
/// works in airplane mode.
@MainActor
final class SpeechSpeaker: ObservableObject {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, language: String = "zh-CN") {
        guard !text.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = language.lowercased().hasPrefix("zh") ? 0.42 : 0.48
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
