import SwiftUI
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

/// One speech engine for every "make the local person hear it" surface: the
/// taxi card, the SOS cards and the phrasebook. Both voices ship with iOS, so
/// speech works in airplane mode.
@MainActor
final class SpeechSpeaker: ObservableObject {
    private let synthesizer = AVSpeechSynthesizer()

    /// The last string actually handed to the synthesizer. The UI reads it back
    /// as a highlight, and a simulator walkthrough asserts on it because nobody
    /// in CI can hear the output.
    @Published private(set) var lastSpoken: String?
    /// Why the audio session refused to activate. Surfaced instead of swallowed:
    /// a silent failure here is indistinguishable from a dead button.
    @Published private(set) var sessionError: String?

    func speak(_ text: String, language: String = "zh-CN") {
        guard !text.isEmpty else { return }
        // Written before the audio stack runs. Session activation and the
        // synthesizer sit between this line and the audible output, so recording
        // the hand-off first keeps the on-screen receipt truthful even when that
        // path stalls — which is the case CI cannot hear and a muted phone cannot show.
        lastSpoken = text
        activatePlaybackSession()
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

    /// `.playback` is the whole fix: the process used to sit on the default
    /// `.soloAmbient`, which obeys the hardware Ring/Silent switch, so a muted
    /// iPhone rendered every utterance and routed nothing to the speaker — no
    /// error, no log, just silence. `.spokenAudio` keeps speech intelligible and
    /// `.duckOthers` lowers background music instead of stopping it.
    private func activatePlaybackSession() {
        #if canImport(UIKit) && os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playback {
                try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            }
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            sessionError = nil
        } catch {
            sessionError = error.localizedDescription
        }
        #endif
    }
}
