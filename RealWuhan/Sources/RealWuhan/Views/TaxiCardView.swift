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

    private var chineseName: String { place.nameZh?.isEmpty == false ? place.nameZh! : place.name }
    private var copyText: String {
        [chineseName, place.address]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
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

                Text(place.address)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                if let metro = place.metro, !metro.isEmpty {
                    Text(metro)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer(minLength: 0)

                HStack(spacing: DesignSystem.Space.sm) {
                    Button {
                        speaker.speak(chineseName)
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
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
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
    }
}

/// Small wrapper so the synthesizer's lifetime follows the card.
@MainActor
final class SpeechSpeaker: ObservableObject {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = 0.42
        synthesizer.speak(utterance)
    }
}
