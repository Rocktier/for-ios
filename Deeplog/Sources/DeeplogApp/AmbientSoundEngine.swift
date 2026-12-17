import AVFoundation
import Foundation
import Observation

/// 本地环境音景（Ambient Soundscape）：不打包任何音频文件，全部由 `AVAudioEngine`
/// 现场合成——粉红噪声经低通滤波做「软雨」底噪，另可叠加一条 60 BPM 的柔和脉冲。
///
/// 行为约定：
/// - 会话类别 `.ambient` + `.mixWithOthers`：跟随静音键、不与用户自己的音乐抢声道。
/// - 不主动 `setActive(false)`：同一 App 里的完成提示音（CompletionChime）共用会话，
///   停掉引擎即可静音，不把会话整个关掉。
/// - 离开 App / 离开计时页立即停止（见 `DeeplogApp` 的 scenePhase 与 `TimerView.onDisappear`）。
/// - 开启 Reduce Motion 时关闭 60 BPM 脉冲（只留平稳底噪），减少节律性刺激。
/// - 引擎与节点由单例强持有；准备一次、循环 buffer 常驻，避免反复 start 时重建。
@MainActor
@Observable
final class AmbientSoundEngine {
    static let shared = AmbientSoundEngine()

    enum DefaultsKey {
        static let volume = "ambientSoundVolume"
        static let pulse = "ambientPulseEnabled"
    }

    /// 合成采样率：与 CompletionChime 一致。
    nonisolated static let sampleRate = 44_100.0
    /// 60 BPM：一拍 1 秒，buffer 里放两拍，循环即 60 次/分钟。
    nonisolated static let pulseBPM = 60.0
    /// 底噪总增益（主人声压在 0.8 以下，保证是「背景」而不是「主角」）。
    private static let masterGain: Float = 0.8

    private let engine = AVAudioEngine()
    private let noisePlayer = AVAudioPlayerNode()
    private let pulsePlayer = AVAudioPlayerNode()
    private var prepared = false
    private var sessionConfigured = false
    private var noiseBuffer: AVAudioPCMBuffer?
    private var pulseBuffer: AVAudioPCMBuffer?
    private var pulseScheduled = false

    private(set) var isPlaying = false
    private(set) var volume: Double
    private(set) var pulseEnabled: Bool
    private(set) var reduceMotion = false

    private init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: DefaultsKey.volume) == nil {
            volume = 0.55
        } else {
            volume = min(1, max(0, defaults.double(forKey: DefaultsKey.volume)))
        }
        pulseEnabled = defaults.bool(forKey: DefaultsKey.pulse)
    }

    // MARK: - 控制

    func toggle() {
        if isPlaying {
            stop()
        } else {
            start()
        }
    }

    func start() {
        guard !isPlaying else { return }
        do {
            try configureIfNeeded()
            if noiseBuffer == nil {
                noiseBuffer = Self.makeRainBuffer(sampleRate: Self.sampleRate, duration: 4.0)
            }
            if let buffer = noiseBuffer {
                noisePlayer.stop()
                noisePlayer.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
            }
            if !engine.isRunning {
                engine.prepare()
                try engine.start()
            }
            applyVolume()
            noisePlayer.play()
            isPlaying = true
            if pulseEnabled && !reduceMotion {
                startPulseIfNeeded()
            }
        } catch {
            // 环境音是增强，不是依赖：音频会话被占用/路由异常时静默失败，不打断计时。
            stop()
        }
    }

    func stop() {
        noisePlayer.stop()
        pulsePlayer.stop()
        pulseScheduled = false
        if engine.isRunning {
            engine.stop()
        }
        isPlaying = false
    }

    func setVolume(_ value: Double) {
        let clamped = min(1, max(0, value))
        volume = clamped
        UserDefaults.standard.set(clamped, forKey: DefaultsKey.volume)
        applyVolume()
    }

    func setPulseEnabled(_ on: Bool) {
        pulseEnabled = on
        UserDefaults.standard.set(on, forKey: DefaultsKey.pulse)
        guard isPlaying else { return }
        if on && !reduceMotion {
            startPulseIfNeeded()
        } else {
            pulsePlayer.stop()
            pulseScheduled = false
        }
    }

    func togglePulse() {
        setPulseEnabled(!pulseEnabled)
    }

    func setReduceMotion(_ on: Bool) {
        guard reduceMotion != on else { return }
        reduceMotion = on
        guard isPlaying else { return }
        if on {
            pulsePlayer.stop()
            pulseScheduled = false
        } else if pulseEnabled {
            startPulseIfNeeded()
        }
    }

    // MARK: - 引擎

    private enum AmbientError: Error {
        case formatUnavailable
    }

    private func configureIfNeeded() throws {
        if !sessionConfigured {
            let session = AVAudioSession.sharedInstance()
            // .ambient：静音键拨到静音即无声；.mixWithOthers：与用户音乐共存。
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            sessionConfigured = true
        }
        guard !prepared else { return }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1) else {
            throw AmbientError.formatUnavailable
        }
        engine.attach(noisePlayer)
        engine.attach(pulsePlayer)
        engine.connect(noisePlayer, to: engine.mainMixerNode, format: format)
        engine.connect(pulsePlayer, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = Float(volume) * Self.masterGain
        prepared = true
    }

    private func applyVolume() {
        guard prepared else { return }
        engine.mainMixerNode.outputVolume = Float(volume) * Self.masterGain
    }

    private func startPulseIfNeeded() {
        guard prepared else { return }
        if pulseBuffer == nil {
            pulseBuffer = Self.makePulseBuffer(
                sampleRate: Self.sampleRate,
                bpm: Self.pulseBPM,
                beats: 2
            )
        }
        if !pulseScheduled, let buffer = pulseBuffer {
            pulsePlayer.stop()
            pulsePlayer.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
            pulseScheduled = true
        }
        if !pulsePlayer.isPlaying {
            pulsePlayer.play()
        }
    }

    // MARK: - 合成（无资源文件）

    /// 软雨底噪：Paul Kellet 粉红噪声滤波 → 一阶低通柔化高频 → 缓慢起伏（整数周期，
    /// 循环接缝处幅度连续）→ 首尾 30ms 淡入淡出防爆音。
    nonisolated static func makeRainBuffer(
        sampleRate: Double = 44_100,
        duration: Double = 4.0
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0
        var lowpass = 0.0
        let fadeDuration = 0.03

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let white = Double.random(in: -1...1)

            b0 = 0.99886 * b0 + white * 0.0555179
            b1 = 0.99332 * b1 + white * 0.0750759
            b2 = 0.96900 * b2 + white * 0.1538520
            b3 = 0.86650 * b3 + white * 0.3104856
            b4 = 0.55000 * b4 + white * 0.5329522
            b5 = -0.7616 * b5 - white * 0.0168980
            let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
            b6 = white * 0.115926

            // 一阶低通：把粉噪的高频再压一点，听感更接近远处雨声而不是电视雪花。
            lowpass += 0.22 * (pink - lowpass)

            // 两个完整周期的缓慢起伏，循环回到开头时幅度无缝衔接。
            let swell = 1.0 + 0.12 * sin(2 * .pi * 2 * t / duration)
            let edge = min(1.0, min(t, duration - t) / fadeDuration)
            let sample = lowpass * 2.2 * swell * edge
            channel[frame] = Float(max(-1, min(1, sample)))
        }
        return buffer
    }

    /// 60 BPM 柔和脉冲：低频正弦（100Hz）带 20ms 起音与指数衰减，
    /// 每拍 1 秒、buffer 长 `beats` 拍并循环；末拍衰减到接近零，循环接缝无爆音。
    nonisolated static func makePulseBuffer(
        sampleRate: Double = 44_100,
        bpm: Double = 60,
        beats: Int = 2
    ) -> AVAudioPCMBuffer? {
        guard bpm > 0, beats > 0 else { return nil }
        let beatLength = 60.0 / bpm
        let duration = beatLength * Double(beats)
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        let attack = 0.02
        let frequency = 100.0
        let amplitude = 0.16

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let phase = t.truncatingRemainder(dividingBy: beatLength)
            let envelope: Double
            if phase < attack {
                envelope = phase / attack
            } else {
                envelope = exp(-(phase - attack) * 11)
            }
            let sample = sin(2 * .pi * frequency * t) * envelope * amplitude
            channel[frame] = Float(max(-1, min(1, sample)))
        }
        return buffer
    }
}
