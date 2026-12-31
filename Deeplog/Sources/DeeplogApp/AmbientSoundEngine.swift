import AVFoundation
import DeeplogCore
import Foundation
import Observation

/// 六条可混音的实时流式合成音轨。全部由 `AVAudioSourceNode` 现场立体声 DSP 合成，不打包任何音频文件。
enum SoundTrack: String, CaseIterable, Identifiable, Sendable {
    case rain
    case brown
    case wind
    case fireplace
    case pulse
    /// 第 6 轨（Pro 品牌专属）：天文台擒纵摆轮（4Hz 精密机械滴答 + 金属谐振阻尼）。
    case escapement

    var id: String { rawValue }

    /// 映射到核心纯 DSP 音轨类型。
    var dspKind: SoundTrackKind {
        switch self {
        case .rain: return .rain
        case .brown: return .brown
        case .wind: return .wind
        case .fireplace: return .fireplace
        case .pulse: return .pulse
        case .escapement: return .escapement
        }
    }

    /// 免费只开放雨声；其余五轨属于 Deeplog Pro。
    var isPro: Bool { self != .rain }

    /// 用户点开某轨时的默认音量。
    var defaultLevel: Double {
        switch self {
        case .rain: return 0.55
        case .brown: return 0.35
        case .wind: return 0.30
        case .fireplace: return 0.30
        case .pulse: return 0.28
        case .escapement: return 0.34
        }
    }

    /// 同时最多混合的轨数：免费 1 轨（仅雨声），Pro 3 轨。
    static let freeMixLimit = 1
    static let proMixLimit = 3
}

/// 场景预设：一组混音快照，复用 4 张 `dl-scene-*` 插画。
struct SoundScenePreset: Identifiable, Equatable, Sendable {
    let id: String
    let artName: String
    let mix: [SoundTrack: Double]

    static let all: [SoundScenePreset] = [
        SoundScenePreset(
            id: "rain-window",
            artName: "dl-scene-rain",
            mix: [.rain: 0.60, .wind: 0.22, .brown: 0.14]
        ),
        SoundScenePreset(
            id: "watch-escapement",
            artName: "dl-scene-pulse",
            mix: [.escapement: 0.42, .fireplace: 0.26, .wind: 0.14]
        ),
        SoundScenePreset(
            id: "desk-dusk",
            artName: "dl-scene-idle",
            mix: [.wind: 0.40, .brown: 0.30, .rain: 0.18]
        ),
        SoundScenePreset(
            id: "quiet-room",
            artName: "dl-scene-empty",
            mix: [.brown: 0.42, .fireplace: 0.28, .wind: 0.15]
        ),
    ]
}

/// 纯逻辑的音频会话策略：把 Notification 的原始值翻译成可测试的事件。
/// 单元测试不需要真的制造来电或拔耳机，只验证映射与判定。
enum SoundSessionPolicy {
    enum InterruptionEvent: Equatable {
        case began
        case ended(shouldResume: Bool)
    }

    static func interruptionEvent(typeRaw: UInt?, optionsRaw: UInt?) -> InterruptionEvent? {
        guard let typeRaw,
              let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return nil }
        switch type {
        case .began:
            return .began
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw ?? 0)
            return .ended(shouldResume: options.contains(.shouldResume))
        @unknown default:
            return nil
        }
    }

    /// 拔耳机（oldDeviceUnavailable）必须立刻停声，避免从扬声器突然外放。
    static func shouldStopForRouteChange(reasonRaw: UInt?) -> Bool {
        guard let reasonRaw,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return false }
        return reason == .oldDeviceUnavailable
    }
}

/// 实时音频线程共享的无锁控制块（纯 POD 值类型，供 UnsafeMutablePointer 零锁/零分配读写）。
private struct TrackRenderControl {
    var targetGain: Float = 0
    var currentGain: Float = 0
    var active: UInt32 = 0
    var binaural: UInt32 = 0
    /// 音频回调每帧平滑写入的 RMS 能量（0...1），主线程直接无锁读取驱动真实频谱。
    var smoothedRMS: Float = 0
}

/// 包装裸指针给 `AVAudioSourceNode` 渲染闭包（仅在 CoreAudio 渲染回调内访问，生命周期由引擎托管）。
private struct UnsafeTrackBridge: @unchecked Sendable {
    let dsp: UnsafeMutablePointer<TrackDSPState>
    let control: UnsafeMutablePointer<TrackRenderControl>
}

/// 单一 `AVAudioEngine` 的天文台实时流式声音引擎：
/// 6 轨独立 `AVAudioSourceNode` 立体声零循环合成 + 问表三谐波到点提示音共用同一引擎与会话。
///
/// 行为约定：
/// - 实时渲染线程严格零堆分配、零 Swift ARC 对象捕获、零重量级锁。
/// - 会话类别 `.playback` + `.mixWithOthers`：锁屏/切走后继续播（Info.plist 声明 audio 后台模式）。
/// - 后台不硬停：只在会话结束 / 暂停 / 手动关声 / 最后 30s 渐弱结束时停。
/// - 来电/闹钟打断：`.began` 暂停，`.ended(.shouldResume)` 自动恢复。
/// - 拔耳机：`oldDeviceUnavailable` 立即停声。
/// - Reduce Motion 只停止视觉波形动画，**绝不静音任何听觉音轨**（包括 Soft Pulse）。
@MainActor
@Observable
final class AmbientSoundEngine {
    static let shared = AmbientSoundEngine()

    enum DefaultsKey {
        static let volume = "ambientSoundVolume"
        static let pulse = "ambientPulseEnabled"
        static let completionChime = "completionChime"
        static let binaural = "soundPulseBinaural"
        static let flowDrift = "ambientFlowDrift"
        static let activePreset = "soundScenePreset"
        static func track(_ track: SoundTrack) -> String { "soundMix.\(track.rawValue)" }
    }

    nonisolated static let sampleRate = 44_100.0
    nonisolated static let pulseBPM = 60.0
    nonisolated static let pulseCarrierHz = 100.0
    nonisolated static let binauralBeatHz = 10.0
    nonisolated static let fadeDurationSeconds: TimeInterval = 30
    /// 滑块允许的最低非零音量：关掉某一轨只能靠点 chip，拖到 0 不会删掉滑块。
    nonisolated static let minimumTrackVolume: Double = 0.05
    private static let masterGain: Float = 0.85
    private static let chimeGain: Float = 0.72

    static var isCompletionChimeEnabled: Bool {
        UserDefaults.standard.bool(forKey: DefaultsKey.completionChime)
    }

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var sourceNodes: [SoundTrack: AVAudioSourceNode] = [:]
    @ObservationIgnored private var dspPointers: [SoundTrack: UnsafeMutablePointer<TrackDSPState>] = [:]
    @ObservationIgnored private var controlPointers: [SoundTrack: UnsafeMutablePointer<TrackRenderControl>] = [:]
    @ObservationIgnored private let chimePlayer = AVAudioPlayerNode()
    @ObservationIgnored private var prepared = false
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var chimeScheduled = false
    @ObservationIgnored private var chimeCleanupTask: Task<Void, Never>?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var deadlineTask: Task<Void, Never>?
    @ObservationIgnored private var previewTask: Task<Void, Never>?
    @ObservationIgnored private var previewFadeLevel: Double = 1
    @ObservationIgnored private var fadeLevel: Double = 1
    @ObservationIgnored private var interruptedWhilePlaying = false
    @ObservationIgnored private var activationOrder: [SoundTrack] = []
    @ObservationIgnored private var deadline: Date?
    @ObservationIgnored private var deadlineFired = false
    @ObservationIgnored private var deadlineArmCount = 0

    /// 付费墙 15 秒实时试听用的临时混音（不覆盖用户偏好设置）。
    @ObservationIgnored private var previewMix: [SoundTrack: Double] = [:]

    private(set) var isPlaying = false
    private(set) var isPreviewing = false
    private(set) var previewRemainingSeconds = 0
    private(set) var trackVolumes: [SoundTrack: Double]
    private(set) var activePresetID: String?
    private(set) var binauralEnabled: Bool
    private(set) var reduceMotion = false
    private(set) var isProUnlocked = true
    private(set) var flowDriftEnabled = false
    @ObservationIgnored private var flowDriftFocusSeconds: TimeInterval = 0
    @ObservationIgnored private var appliedFlowDriftDepth: Double = -1

    private init() {
        let defaults = UserDefaults.standard
        var volumes: [SoundTrack: Double] = [:]
        let hasMix = SoundTrack.allCases.contains { defaults.object(forKey: DefaultsKey.track($0)) != nil }
        if hasMix {
            for track in SoundTrack.allCases {
                volumes[track] = min(1, max(0, defaults.double(forKey: DefaultsKey.track(track))))
            }
        } else {
            let legacyVolume = defaults.object(forKey: DefaultsKey.volume) == nil
                ? 0.55
                : min(1, max(0, defaults.double(forKey: DefaultsKey.volume)))
            volumes[.rain] = legacyVolume
            volumes[.brown] = 0
            volumes[.wind] = 0
            volumes[.fireplace] = 0
            volumes[.pulse] = defaults.bool(forKey: DefaultsKey.pulse) ? SoundTrack.pulse.defaultLevel : 0
            volumes[.escapement] = 0
        }
        trackVolumes = volumes.mapValues { AmbientSoundEngine.clampedVolume($0) }
        binauralEnabled = defaults.bool(forKey: DefaultsKey.binaural)
        flowDriftEnabled = defaults.bool(forKey: DefaultsKey.flowDrift)
        let savedPreset = defaults.string(forKey: DefaultsKey.activePreset)
        activePresetID = savedPreset.flatMap { id in
            SoundScenePreset.all.contains { $0.id == id } ? id : nil
        }
        installObserversIfNeeded()
        normalizeForEntitlement()
        activationOrder = SoundTrack.allCases.filter { (trackVolumes[$0] ?? 0) > 0.001 }
    }

    // MARK: - 派生状态

    var activeTracks: [SoundTrack] {
        SoundTrack.allCases.filter { (trackVolumes[$0] ?? 0) > 0.001 }
    }

    var activeTrackCount: Int { activeTracks.count }

    var mixLimit: Int {
        isProUnlocked ? SoundTrack.proMixLimit : SoundTrack.freeMixLimit
    }

    /// 0...1 的混音静态能量基准。
    var mixEnergy: Double {
        var total = 0.0
        for track in activeTracks {
            let volume = trackVolumes[track] ?? 0
            let weight: Double
            switch track {
            case .rain: weight = 1.00
            case .brown: weight = 0.78
            case .wind: weight = 0.90
            case .fireplace: weight = 0.85
            case .pulse: weight = 0.72
            case .escapement: weight = 0.88
            }
            total += volume * weight
        }
        return min(1, total / 1.1)
    }

    /// 从音频线程无锁读取的实时混合 RMS 包络（0...1），驱动 `SpectrumWaveform` 真实跳动。
    var liveAudioEnergy: Double {
        guard isPlaying || isPreviewing else { return 0 }
        var sumSquares: Double = 0
        for track in SoundTrack.allCases {
            guard let ctrl = controlPointers[track] else { continue }
            let rms = Double(ctrl.pointee.smoothedRMS)
            sumSquares += rms * rms
        }
        let combined = sqrt(sumSquares)
        // 把实际 RMS（典型 0.04...0.26）平滑映射到 0.18...1.0，与基准能量温和融合
        let normalizedRMS = min(1.0, combined * 4.4)
        let fallback = isPreviewing ? 0.65 : mixEnergy
        return combined > 0.002 ? max(0.16, min(1.0, normalizedRMS * 0.75 + fallback * 0.25)) : fallback
    }

    var activePreset: SoundScenePreset? {
        guard let activePresetID else { return nil }
        return SoundScenePreset.all.first { $0.id == activePresetID }
    }

    func volume(for track: SoundTrack) -> Double {
        trackVolumes[track] ?? 0
    }

    func isTrackActive(_ track: SoundTrack) -> Bool {
        volume(for: track) > 0.001
    }

    func canActivate(_ track: SoundTrack) -> Bool {
        if track.isPro && !isProUnlocked { return false }
        return true
    }

    func replacementCandidate() -> SoundTrack? {
        if let earliest = activationOrder.first(where: { isTrackActive($0) }) {
            return earliest
        }
        return activeTracks.min { volume(for: $0) < volume(for: $1) }
    }

    nonisolated static func clampedVolume(_ raw: Double) -> Double {
        guard raw > 0.001 else { return 0 }
        return min(1, max(minimumTrackVolume, raw))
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
        if isPreviewing {
            stopPreview()
        }
        guard !isPlaying else { return }
        ensureDefaultMixIfNeeded()
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            fadeTask?.cancel()
            fadeTask = nil
            fadeLevel = 1
            isPlaying = true
            applyRenderControls()
            try ensureEngineRunning()
            rearmDeadlineIfNeeded()
        } catch {
            isPlaying = false
            applyRenderControls()
        }
    }

    func stop() {
        fadeTask?.cancel()
        fadeTask = nil
        fadeLevel = 1
        isPlaying = false
        interruptedWhilePlaying = false
        applyRenderControls()
        stopEngineIfIdle()
    }

    /// 付费墙 15 秒实时立体声试听（默认 3 轨 Rain + Escapement + Fireplace，不修改用户已存混音配置，结束自动柔和淡出）。
    func startPreview(
        mix: [SoundTrack: Double] = [.rain: 0.46, .escapement: 0.34, .fireplace: 0.22],
        duration: TimeInterval = 15
    ) {
        stopPreview()
        if isPlaying {
            stop()
        }
        previewMix = mix
        previewFadeLevel = 1
        previewRemainingSeconds = max(1, Int(duration.rounded(.up)))
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            isPreviewing = true
            applyRenderControls()
            try ensureEngineRunning()
        } catch {
            isPreviewing = false
            previewMix = [:]
            previewRemainingSeconds = 0
            applyRenderControls()
            return
        }

        previewTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let totalSeconds = max(1, Int(duration.rounded(.up)))
            for remaining in stride(from: totalSeconds, through: 1, by: -1) {
                self.previewRemainingSeconds = remaining
                if remaining <= 2 {
                    self.previewFadeLevel = Double(remaining) / 3.0
                    self.applyRenderControls()
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, self.isPreviewing else { return }
            }
            self.stopPreview()
        }
    }

    func stopPreview() {
        previewTask?.cancel()
        previewTask = nil
        guard isPreviewing else { return }
        isPreviewing = false
        previewMix = [:]
        previewFadeLevel = 1
        previewRemainingSeconds = 0
        applyRenderControls()
        stopEngineIfIdle()
    }

    /// 最后 30s 渐弱：linear fade 到 0 后停声；不阻塞主线程。
    func fadeOutAndStop(over duration: TimeInterval = AmbientSoundEngine.fadeDurationSeconds) {
        guard isPlaying else { return }
        fadeTask?.cancel()
        guard duration > 0 else {
            stop()
            return
        }
        let steps = max(1, Int(duration.rounded(.up)))
        let stepDuration = duration / Double(steps)
        fadeTask = Task { @MainActor [weak self] in
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: UInt64(stepDuration * 1_000_000_000))
                guard let self, !Task.isCancelled else { return }
                self.fadeLevel = max(0, 1 - Double(step) / Double(steps))
                self.applyRenderControls()
            }
            guard let self, !Task.isCancelled else { return }
            self.stop()
        }
    }

    // MARK: - 到点调度（锁屏/后台也能收尾）

    func scheduleDeadline(_ deadline: Date?) {
        guard let deadline else {
            deadlineTask?.cancel()
            deadlineTask = nil
            self.deadline = nil
            return
        }
        if self.deadline == deadline {
            if deadlineFired || deadlineTask != nil { return }
        } else {
            fadeLevel = 1
        }
        deadlineTask?.cancel()
        deadlineTask = nil
        self.deadline = deadline
        deadlineFired = false
        armDeadlineTask(for: deadline)
    }

    var scheduledDeadline: Date? { deadline }
    var currentFadeLevel: Double { fadeLevel }
    var deadlineTaskGeneration: Int { deadlineArmCount }

    func setFadeLevelForTesting(_ level: Double) {
        fadeLevel = min(1, max(0, level))
    }

    func completeDeepModeDeadline() {
        if let deadline {
            fireDeadline(for: deadline)
        } else {
            guard !deadlineFired else { return }
            deadlineFired = true
            playCompletionChimeIfEnabled()
            stop()
        }
    }

    private func rearmDeadlineIfNeeded() {
        guard let deadline, !deadlineFired else { return }
        armDeadlineTask(for: deadline)
    }

    private func armDeadlineTask(for deadline: Date) {
        deadlineTask?.cancel()
        deadlineArmCount &+= 1
        deadlineTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let remaining = deadline.timeIntervalSinceNow
            if remaining > Self.fadeDurationSeconds {
                try? await Task.sleep(nanoseconds: Self.nanoseconds(remaining - Self.fadeDurationSeconds))
                guard !Task.isCancelled, self.deadline == deadline, !self.deadlineFired else { return }
            }
            let fadeRemaining = deadline.timeIntervalSinceNow
            if fadeRemaining > 0 {
                if self.isPlaying {
                    await self.runDeadlineFade(for: deadline, over: fadeRemaining)
                    guard !Task.isCancelled, self.deadline == deadline, !self.deadlineFired else { return }
                } else {
                    try? await Task.sleep(nanoseconds: Self.nanoseconds(fadeRemaining))
                    guard !Task.isCancelled, self.deadline == deadline, !self.deadlineFired else { return }
                }
            }
            self.fireDeadline(for: deadline)
        }
    }

    private func runDeadlineFade(for deadline: Date, over duration: TimeInterval) async {
        guard duration > 0 else {
            fadeLevel = 0
            applyRenderControls()
            return
        }
        let timeBasedLevel = min(1, max(0, duration / Self.fadeDurationSeconds))
        let startLevel = min(fadeLevel, timeBasedLevel)
        fadeLevel = startLevel
        applyRenderControls()
        let steps = max(1, Int(duration.rounded(.up)))
        let stepDuration = duration / Double(steps)
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: Self.nanoseconds(stepDuration))
            guard !Task.isCancelled, self.deadline == deadline, !deadlineFired else { return }
            self.fadeLevel = max(0, startLevel * (1 - Double(step) / Double(steps)))
            self.applyRenderControls()
        }
    }

    private func fireDeadline(for deadline: Date) {
        guard self.deadline == deadline, !deadlineFired else { return }
        deadlineFired = true
        let pendingTask = deadlineTask
        deadlineTask = nil
        pendingTask?.cancel()
        playCompletionChimeIfEnabled()
        stop()
    }

    private nonisolated static func nanoseconds(_ seconds: TimeInterval) -> UInt64 {
        UInt64(max(0, seconds) * 1_000_000_000)
    }

    func setProUnlocked(_ unlocked: Bool) {
        guard isProUnlocked != unlocked else { return }
        isProUnlocked = unlocked
        if !unlocked {
            for track in SoundTrack.allCases where track.isPro {
                if (trackVolumes[track] ?? 0) > 0 {
                    trackVolumes[track] = 0
                    UserDefaults.standard.set(0, forKey: DefaultsKey.track(track))
                }
            }
            if activePresetID != nil {
                activePresetID = nil
                UserDefaults.standard.removeObject(forKey: DefaultsKey.activePreset)
            }
            activationOrder.removeAll { !isTrackActive($0) }
            if isPlaying {
                applyRenderControls()
            }
        }
        refreshFlowDrift()
    }

    /// Flow Drift：随专注时长缓慢演化高频与低频包裹感（Pro）。开关持久化。
    func setFlowDriftEnabled(_ on: Bool) {
        guard isProUnlocked else { return }
        guard flowDriftEnabled != on else { return }
        flowDriftEnabled = on
        UserDefaults.standard.set(on, forKey: DefaultsKey.flowDrift)
        refreshFlowDrift()
    }

    func toggleFlowDrift() {
        setFlowDriftEnabled(!flowDriftEnabled)
    }

    /// AppModel 每秒/每次状态转移调用；只更新预计算系数，不碰渲染内循环。
    func updateFlowDrift(focusElapsedSeconds: TimeInterval) {
        flowDriftFocusSeconds = max(0, focusElapsedSeconds.isFinite ? focusElapsedSeconds : 0)
        refreshFlowDrift()
    }

    private func refreshFlowDrift() {
        guard prepared else { return }
        let enabling = isProUnlocked && flowDriftEnabled
        let depth = enabling ? FlowDriftEnvelope.depth(afterFocusSeconds: flowDriftFocusSeconds) : 0
        guard abs(depth - appliedFlowDriftDepth) > 0.0005 || (depth == 0 && appliedFlowDriftDepth != 0) else { return }
        appliedFlowDriftDepth = depth
        for (_, pointer) in dspPointers {
            pointer.pointee.setFlowDrift(enabled: enabling && depth > 0, depth: depth)
        }
    }

    func setTrackVolume(_ value: Double, for track: SoundTrack) {
        guard !(track.isPro && !isProUnlocked) else { return }
        let clamped = Self.clampedVolume(value)
        let currentlyActive = isTrackActive(track)
        if clamped > 0.001 && !currentlyActive && activeTrackCount >= mixLimit {
            return
        }
        trackVolumes[track] = clamped
        UserDefaults.standard.set(clamped, forKey: DefaultsKey.track(track))
        if clamped > 0.001 {
            if !activationOrder.contains(track) { activationOrder.append(track) }
        } else {
            activationOrder.removeAll { $0 == track }
        }
        if activePresetID != nil {
            activePresetID = nil
            UserDefaults.standard.removeObject(forKey: DefaultsKey.activePreset)
        }
        if activeTrackCount == 0 {
            if isPlaying { stop() }
            return
        }
        if isPlaying {
            applyRenderControls()
        }
    }

    @discardableResult
    func toggleTrack(_ track: SoundTrack) -> Bool {
        if track.isPro && !isProUnlocked { return false }
        if isTrackActive(track) {
            setTrackVolume(0, for: track)
            return true
        }
        if activeTrackCount >= mixLimit,
           let candidate = replacementCandidate(),
           candidate != track {
            setTrackVolume(0, for: candidate)
        }
        setTrackVolume(track.defaultLevel, for: track)
        return true
    }

    func selectPreset(_ preset: SoundScenePreset) {
        guard isProUnlocked else { return }
        applyMix(preset.mix)
        activePresetID = preset.id
        UserDefaults.standard.set(preset.id, forKey: DefaultsKey.activePreset)
        if isPlaying {
            applyRenderControls()
        }
    }

    func setBinauralEnabled(_ on: Bool) {
        guard binauralEnabled != on else { return }
        binauralEnabled = on
        UserDefaults.standard.set(on, forKey: DefaultsKey.binaural)
        applyRenderControls()
    }

    func toggleBinaural() {
        setBinauralEnabled(!binauralEnabled)
    }

    /// 减弱动态效果仅用于界面层停止波形动画，不再静音任何听觉音轨。
    func setReduceMotion(_ on: Bool) {
        reduceMotion = on
    }

    // MARK: - 问表到点提示音（Minute Repeater 三谐波金属音簧）

    func playCompletionChimeIfEnabled() {
        guard Self.isCompletionChimeEnabled else { return }
        playCompletionChime()
    }

    func playCompletionChime() {
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            try ensureEngineRunning()
            guard let buffer = Self.makeChimeBuffer() else { return }
            chimePlayer.stop()
            chimePlayer.volume = Self.chimeGain
            chimePlayer.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            chimePlayer.play()
            chimeScheduled = true
            scheduleChimeCleanup()
        } catch {
            // 提示音是增强，不是依赖：播不出来不打断计时收尾。
        }
    }

    // MARK: - 实时流式 AVAudioSourceNode 音频图

    private enum SoundError: Error {
        case formatUnavailable
    }

    private func configureSessionIfNeeded() throws {
        let session = AVAudioSession.sharedInstance()
        if !sessionConfigured {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            sessionConfigured = true
        }
        try session.setActive(true)
    }

    private func configureGraphIfNeeded() throws {
        guard !prepared else { return }
        guard let stereo = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 2) else {
            throw SoundError.formatUnavailable
        }

        for track in SoundTrack.allCases {
            let dspPtr = UnsafeMutablePointer<TrackDSPState>.allocate(capacity: 1)
            dspPtr.initialize(to: TrackDSPState(
                kind: track.dspKind,
                sampleRate: Self.sampleRate,
                binauralEnabled: binauralEnabled
            ))
            let ctrlPtr = UnsafeMutablePointer<TrackRenderControl>.allocate(capacity: 1)
            ctrlPtr.initialize(to: TrackRenderControl())
            dspPointers[track] = dspPtr
            controlPointers[track] = ctrlPtr

            let bridge = UnsafeTrackBridge(dsp: dspPtr, control: ctrlPtr)
            // 实时渲染闭包：严格零堆分配、零 Swift ARC 对象、零锁。
            let node = AVAudioSourceNode(format: stereo) { _, _, frameCount, audioBufferList -> OSStatus in
                let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
                guard abl.count >= 2,
                      let outL = abl[0].mData?.assumingMemoryBound(to: Float.self),
                      let outR = abl[1].mData?.assumingMemoryBound(to: Float.self)
                else { return noErr }

                let count = Int(frameCount)
                let ctrl = bridge.control
                let dsp = bridge.dsp

                let target = ctrl.pointee.active != 0 ? ctrl.pointee.targetGain : 0
                var gain = ctrl.pointee.currentGain
                dsp.pointee.binauralEnabled = (ctrl.pointee.binaural != 0)

                // 完全静音且增益已落底：快速清零并跳过 DSP 算力
                if target <= 0.0001 && gain <= 0.0001 {
                    for i in 0..<count {
                        outL[i] = 0
                        outR[i] = 0
                    }
                    ctrl.pointee.currentGain = 0
                    ctrl.pointee.smoothedRMS *= 0.8
                    return noErr
                }

                // 每采样平滑渐变增益，防止切换/淡出拉链爆音
                let coeff: Float = 0.0025
                var sumSq: Float = 0
                for i in 0..<count {
                    gain += (target - gain) * coeff
                    let frame = dsp.pointee.nextStereoFrame()
                    let l = frame.left * gain
                    let r = frame.right * gain
                    outL[i] = l
                    outR[i] = r
                    sumSq += 0.5 * (l * l + r * r)
                }
                ctrl.pointee.currentGain = gain
                let blockRMS = count > 0 ? sqrtf(sumSq / Float(count)) : 0
                ctrl.pointee.smoothedRMS = ctrl.pointee.smoothedRMS * 0.72 + blockRMS * 0.28
                return noErr
            }

            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: stereo)
            sourceNodes[track] = node
        }

        engine.attach(chimePlayer)
        engine.connect(chimePlayer, to: engine.mainMixerNode, format: stereo)
        engine.mainMixerNode.outputVolume = Self.masterGain
        chimePlayer.volume = Self.chimeGain
        prepared = true
        applyRenderControls()
        appliedFlowDriftDepth = -1
        refreshFlowDrift()
    }

    @discardableResult
    private func ensureEngineRunning() throws -> Bool {
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
        return true
    }

    private func ensureDefaultMixIfNeeded() {
        guard activeTrackCount == 0 else { return }
        trackVolumes[.rain] = SoundTrack.rain.defaultLevel
        UserDefaults.standard.set(SoundTrack.rain.defaultLevel, forKey: DefaultsKey.track(.rain))
        if !activationOrder.contains(.rain) { activationOrder.append(.rain) }
        activePresetID = nil
        UserDefaults.standard.removeObject(forKey: DefaultsKey.activePreset)
    }

    private func normalizeForEntitlement() {
        guard !isProUnlocked else { return }
        for track in SoundTrack.allCases where track.isPro {
            trackVolumes[track] = 0
        }
        activePresetID = nil
        if activeTracks.count > SoundTrack.freeMixLimit {
            for track in activeTracks.dropFirst(SoundTrack.freeMixLimit) {
                trackVolumes[track] = 0
            }
        }
        activationOrder.removeAll { !isTrackActive($0) }
    }

    private func applyMix(_ mix: [SoundTrack: Double]) {
        for track in SoundTrack.allCases {
            let value = Self.clampedVolume(mix[track] ?? 0)
            trackVolumes[track] = value
            UserDefaults.standard.set(value, forKey: DefaultsKey.track(track))
        }
        activationOrder = SoundTrack.allCases.filter { (trackVolumes[$0] ?? 0) > 0.001 }
    }

    private func applyRenderControls() {
        guard prepared else { return }
        for track in SoundTrack.allCases {
            guard let ctrl = controlPointers[track] else { continue }
            ctrl.pointee.binaural = binauralEnabled ? 1 : 0
            if isPreviewing {
                let vol = (previewMix[track] ?? 0) * previewFadeLevel
                ctrl.pointee.active = vol > 0.001 ? 1 : 0
                ctrl.pointee.targetGain = Float(vol)
            } else if isPlaying {
                let vol = (trackVolumes[track] ?? 0) * fadeLevel
                ctrl.pointee.active = vol > 0.001 ? 1 : 0
                ctrl.pointee.targetGain = Float(vol)
            } else {
                ctrl.pointee.active = 0
                ctrl.pointee.targetGain = 0
            }
        }
        engine.mainMixerNode.outputVolume = Self.masterGain
        chimePlayer.volume = Self.chimeGain
    }

    private func scheduleChimeCleanup() {
        chimeCleanupTask?.cancel()
        chimeCleanupTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            guard let self, !Task.isCancelled else { return }
            self.chimePlayer.stop()
            self.chimeScheduled = false
            self.chimeCleanupTask = nil
            self.stopEngineIfIdle()
        }
    }

    private func stopEngineIfIdle() {
        guard !isPlaying, !isPreviewing, !chimeScheduled else { return }
        if engine.isRunning {
            engine.stop()
        }
        guard sessionConfigured else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - 中断与路由变化

    private func installObserversIfNeeded() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleRouteChange(reasonRaw: reasonRaw)
            }
        })
    }

    private func handleInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let event = SoundSessionPolicy.interruptionEvent(typeRaw: typeRaw, optionsRaw: optionsRaw) else { return }
        switch event {
        case .began:
            if isPreviewing { stopPreview() }
            guard isPlaying else { return }
            interruptedWhilePlaying = true
            pauseForInterruption()
        case .ended(let shouldResume):
            guard interruptedWhilePlaying else { return }
            interruptedWhilePlaying = false
            if shouldResume {
                resumeAfterInterruption()
            }
        }
    }

    private func pauseForInterruption() {
        fadeTask?.cancel()
        fadeTask = nil
        fadeLevel = 1
        isPlaying = false
        applyRenderControls()
        if engine.isRunning {
            engine.stop()
        }
    }

    private func resumeAfterInterruption() {
        guard !isPlaying, activeTrackCount > 0 else { return }
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            fadeLevel = 1
            isPlaying = true
            applyRenderControls()
            try ensureEngineRunning()
            rearmDeadlineIfNeeded()
        } catch {
            isPlaying = false
            applyRenderControls()
        }
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        guard SoundSessionPolicy.shouldStopForRouteChange(reasonRaw: reasonRaw) else { return }
        if isPreviewing { stopPreview() }
        guard isPlaying else { return }
        stop()
    }

    // MARK: - 与核心 DSP 共源的离线立体声缓冲工厂（单测与问表提示音共用）

    private nonisolated static func makeStereoBuffer(
        left: [Float],
        right: [Float],
        sampleRate: Double
    ) -> AVAudioPCMBuffer? {
        let count = min(left.count, right.count)
        guard count > 0,
              let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let outL = buffer.floatChannelData?[0],
              let outR = buffer.floatChannelData?[1]
        else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for i in 0..<count {
            outL[i] = left[i]
            outR[i] = right[i]
        }
        return buffer
    }

    nonisolated static func makeTrackBuffer(
        _ track: SoundTrack,
        sampleRate: Double = 44_100,
        duration: Double = 4.0,
        binaural: Bool = false
    ) -> AVAudioPCMBuffer? {
        let rendered = SoundscapeDSP.renderTrack(
            track.dspKind,
            seconds: duration,
            sampleRate: sampleRate,
            binaural: binaural
        )
        return makeStereoBuffer(left: rendered.left, right: rendered.right, sampleRate: sampleRate)
    }

    nonisolated static func makeRainBuffer(sampleRate: Double = 44_100, duration: Double = 4.0) -> AVAudioPCMBuffer? {
        makeTrackBuffer(.rain, sampleRate: sampleRate, duration: duration)
    }

    nonisolated static func makeBrownBuffer(sampleRate: Double = 44_100, duration: Double = 4.0) -> AVAudioPCMBuffer? {
        makeTrackBuffer(.brown, sampleRate: sampleRate, duration: duration)
    }

    nonisolated static func makeWindBuffer(sampleRate: Double = 44_100, duration: Double = 6.0) -> AVAudioPCMBuffer? {
        makeTrackBuffer(.wind, sampleRate: sampleRate, duration: duration)
    }

    nonisolated static func makeFireplaceBuffer(sampleRate: Double = 44_100, duration: Double = 4.0) -> AVAudioPCMBuffer? {
        makeTrackBuffer(.fireplace, sampleRate: sampleRate, duration: duration)
    }

    nonisolated static func makePulseBuffer(
        sampleRate: Double = 44_100,
        bpm: Double = 60,
        beats: Int = 2,
        binaural: Bool = false
    ) -> AVAudioPCMBuffer? {
        guard bpm > 0, beats > 0 else { return nil }
        let duration = (60.0 / bpm) * Double(beats)
        return makeTrackBuffer(.pulse, sampleRate: sampleRate, duration: duration, binaural: binaural)
    }

    nonisolated static func makeEscapementBuffer(sampleRate: Double = 44_100, duration: Double = 4.0) -> AVAudioPCMBuffer? {
        makeTrackBuffer(.escapement, sampleRate: sampleRate, duration: duration)
    }

    /// 问表到点提示音（Minute Repeater）：三谐波金属音簧双轻叩，立体声，无削波。
    nonisolated static func makeChimeBuffer(sampleRate: Double = 44_100) -> AVAudioPCMBuffer? {
        let rendered = SoundscapeDSP.renderMinuteRepeater(sampleRate: sampleRate)
        return makeStereoBuffer(left: rendered.left, right: rendered.right, sampleRate: sampleRate)
    }
}
