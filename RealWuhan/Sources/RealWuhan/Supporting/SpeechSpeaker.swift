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
    /// Session activation and the first utterance both wait on the audio XPC
    /// service, and a headless simulator has no audio service to answer them.
    /// Running that wait on the main actor holds the main thread, which stops the
    /// card repainting — so even a receipt written before the call stays invisible.
    /// The audio stack therefore gets its own queue and never touches the main one.
    private let audioQueue = DispatchQueue(label: "com.rocktier.realwuhan.speech")

    /// The last string actually handed to the synthesizer. The UI reads it back
    /// as a highlight, and a simulator walkthrough asserts on it because nobody
    /// in CI can hear the output.
    @Published private(set) var lastSpoken: String?
    /// Why the audio session refused to activate. Surfaced instead of swallowed:
    /// a silent failure here is indistinguishable from a dead button.
    @Published private(set) var sessionError: String?

    func speak(_ text: String, language: String = "zh-CN") {
        guard !text.isEmpty else { return }
        // Written before the audio stack runs, and on a thread the audio stack
        // cannot block, so the on-screen receipt stays truthful whether or not
        // the phone can reach a voice.
        lastSpoken = text
        sessionError = nil
        let synthesizer = self.synthesizer
        audioQueue.async {
            let failure = activateSpeechSession()
            if synthesizer.isSpeaking {
                synthesizer.stopSpeaking(at: .immediate)
            }
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: language)
            utterance.rate = language.lowercased().hasPrefix("zh") ? 0.42 : 0.48
            synthesizer.speak(utterance)
            if let failure {
                Task { @MainActor in self.sessionError = failure }
            }
        }
    }

    func stop() {
        let synthesizer = self.synthesizer
        audioQueue.async {
            if synthesizer.isSpeaking {
                synthesizer.stopSpeaking(at: .immediate)
            }
        }
    }
}

/// `.playback` is the whole fix: the process used to sit on the default
/// `.soloAmbient`, which obeys the hardware Ring/Silent switch, so a muted
/// iPhone rendered every utterance and routed nothing to the speaker — no
/// error, no log, just silence. `.spokenAudio` keeps speech intelligible and
/// `.duckOthers` lowers background music instead of stopping it.
///
/// A free function, not a member: `SpeechSpeaker` is `@MainActor`, so a member
/// here would drag the blocking `setActive` call back onto the main thread.
/// Returns `nil` when the session took, otherwise the reason it refused.
private func activateSpeechSession() -> String? {
    #if canImport(UIKit) && os(iOS)
    let session = AVAudioSession.sharedInstance()
    do {
        if session.category != .playback {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        }
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        return nil
    } catch {
        return error.localizedDescription
    }
    #else
    return nil
    #endif
}
