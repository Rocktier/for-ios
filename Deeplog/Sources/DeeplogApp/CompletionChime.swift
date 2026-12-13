import AVFoundation
import Foundation

/// 到点提示音（1.4，对标 Focused Work）：**默认关闭**，开了也只是一声低频清响。
///
/// 设计取舍：
/// - 不带音频资源文件：用 `AVAudioEngine` 现场合成一条 180Hz 正弦 + 快速衰减包络，
///   600ms 内结束。省掉 asset，也不会因为换了主题就多一个包里多一份音频。
/// - 会话类别 `.ambient`：尊重静音键、不与用户正在放的音乐抢声道。
/// - 开关走 `UserDefaults["completionChime"]`，默认 false —— 计时器突然出声是最招人烦的失礼。
@MainActor
final class CompletionChime {
    static let shared = CompletionChime()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var prepared = false

    static let defaultsKey = "completionChime"

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    /// 到点调用：开关关着就静默返回，不创建音频会话。
    func playIfEnabled() {
        guard Self.isEnabled else { return }
        play()
    }

    func play() {
        do {
            if !prepared {
                try prepare()
            }
            guard let buffer = makeChimeBuffer() else { return }
            if !engine.isRunning {
                try engine.start()
            }
            player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            if !player.isPlaying {
                player.play()
            }
        } catch {
            // 提示音是增强，不是依赖：播不出来不打断计时收尾。
        }
    }

    private func prepare() throws {
        let session = AVAudioSession.sharedInstance()
        // .ambient：跟随静音键、可与其他音频混音。不用 .playback，那会盖掉用户自己的音乐。
        try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.6
        prepared = true
    }

    /// 一条 600ms 的 180Hz 正弦，带 8ms 起音与指数衰减，避免爆音。
    ///
    /// 内部可见（而非 private）：`DeeplogTests` 要断言帧数与非零振幅，
    /// 防「某次改动把包络写成 0」这种只有真机听才知道的静音回归。
    func makeChimeBuffer() -> AVAudioPCMBuffer? {
        let sampleRate = 44_100.0
        let duration = 0.6
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        let frequency = 180.0
        let attack = 0.008
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let envelope: Double
            if t < attack {
                envelope = t / attack
            } else {
                // 指数衰减到 -60dB 左右
                envelope = exp(-(t - attack) * 7.5)
            }
            channel[frame] = Float(sin(2 * .pi * frequency * t) * envelope * 0.5)
        }
        return buffer
    }
}
