import AVFoundation
import Foundation
import Observation

/// 五条可混音的合成音轨。全部由 `AVAudioEngine` 现场 DSP 合成，不打包任何音频文件。
enum SoundTrack: String, CaseIterable, Identifiable, Sendable {
    case rain
    case brown
    case wind
    case fireplace
    case pulse

    var id: String { rawValue }

    /// 免费只开放雨声与褐噪声；其余轨属于 Deeplog Pro。
    var isPro: Bool { self != .rain && self != .brown }

    /// 用户点开某轨时的默认音量。
    var defaultLevel: Double {
        switch self {
        case .rain: return 0.55
        case .brown: return 0.35
        case .wind: return 0.30
        case .fireplace: return 0.30
        case .pulse: return 0.28
        }
    }

    /// 同时最多混合的轨数：免费 2 轨（雨+褐噪），Pro 3 轨。
    static let freeMixLimit = 2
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
            mix: [.pulse: 0.38, .fireplace: 0.32, .wind: 0.12]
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

/// 单一 `AVAudioEngine` 的声音引擎：环境音景（5 轨可混音）+ 到点提示音共用一套引擎与会话。
///
/// 行为约定：
/// - 会话类别 `.playback` + `.mixWithOthers`：锁屏/切走后继续播（Info.plist 声明 audio 后台模式），
///   同时不抢用户自己的音乐；静音键不再静默（`.ambient` → `.playback` 的取舍）。
/// - 后台不硬停：只在会话结束 / 暂停 / 手动关声 / 最后 30s 渐弱结束时停。
/// - 来电/闹钟打断：`.began` 暂停，`.ended(.shouldResume)` 自动恢复。
/// - 拔耳机：`oldDeviceUnavailable` 立即停声。
/// - Reduce Motion 打开时静音 Soft Pulse（保留混音设置，不删配置）。
@MainActor
@Observable
final class AmbientSoundEngine {
    static let shared = AmbientSoundEngine()

    enum DefaultsKey {
        static let volume = "ambientSoundVolume" // 1.8 旧单旋钮，仅用于迁移
        static let pulse = "ambientPulseEnabled" // 1.8 旧脉冲开关，仅用于迁移
        static let completionChime = "completionChime"
        static let binaural = "soundPulseBinaural"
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
    private static let masterGain: Float = 0.8
    private static let chimeGain: Float = 0.6

    static var isCompletionChimeEnabled: Bool {
        UserDefaults.standard.bool(forKey: DefaultsKey.completionChime)
    }

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var players: [SoundTrack: AVAudioPlayerNode] = [:]
    @ObservationIgnored private let chimePlayer = AVAudioPlayerNode()
    @ObservationIgnored private var prepared = false
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var buffers: [SoundTrack: AVAudioPCMBuffer] = [:]
    @ObservationIgnored private var scheduledTracks: Set<SoundTrack> = []
    @ObservationIgnored private var chimeScheduled = false
    @ObservationIgnored private var chimeCleanupTask: Task<Void, Never>?
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private var deadlineTask: Task<Void, Never>?
    @ObservationIgnored private var fadeLevel: Double = 1
    @ObservationIgnored private var interruptedWhilePlaying = false
    @ObservationIgnored private var activationOrder: [SoundTrack] = []
    @ObservationIgnored private var deadline: Date?
    @ObservationIgnored private var deadlineFired = false
    @ObservationIgnored private var deadlineArmCount = 0

    private(set) var isPlaying = false
    private(set) var trackVolumes: [SoundTrack: Double]
    private(set) var activePresetID: String?
    private(set) var binauralEnabled: Bool
    private(set) var reduceMotion = false
    private(set) var isProUnlocked = true

    private init() {
        let defaults = UserDefaults.standard
        var volumes: [SoundTrack: Double] = [:]
        let hasMix = SoundTrack.allCases.contains { defaults.object(forKey: DefaultsKey.track($0)) != nil }
        if hasMix {
            for track in SoundTrack.allCases {
                volumes[track] = min(1, max(0, defaults.double(forKey: DefaultsKey.track(track))))
            }
        } else {
            // 1.8 旧偏好迁移：单音量旋钮 = 雨声；旧脉冲开关 = Soft Pulse 默认音量。
            let legacyVolume = defaults.object(forKey: DefaultsKey.volume) == nil
                ? 0.55
                : min(1, max(0, defaults.double(forKey: DefaultsKey.volume)))
            volumes[.rain] = legacyVolume
            volumes[.brown] = 0
            volumes[.wind] = 0
            volumes[.fireplace] = 0
            volumes[.pulse] = defaults.bool(forKey: DefaultsKey.pulse) ? SoundTrack.pulse.defaultLevel : 0
        }
        trackVolumes = volumes.mapValues { AmbientSoundEngine.clampedVolume($0) }
        binauralEnabled = defaults.bool(forKey: DefaultsKey.binaural)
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

    /// 0...1 的混音能量：驱动频谱振幅与主场景判断。
    var mixEnergy: Double {
        var total = 0.0
        for track in activeTracks {
            if reduceMotion && track == .pulse { continue }
            let volume = trackVolumes[track] ?? 0
            let weight: Double
            switch track {
            case .rain: weight = 1.00
            case .brown: weight = 0.78
            case .wind: weight = 0.90
            case .fireplace: weight = 0.85
            case .pulse: weight = 0.70
            }
            total += volume * weight
        }
        return min(1, total / 1.1)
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

    /// 点某一轨之前调用：已激活可关；未解锁的 Pro 轨不可点；满员时会替换最早点开的轨。
    func canActivate(_ track: SoundTrack) -> Bool {
        if track.isPro && !isProUnlocked { return false }
        return true
    }

    /// 混音满员时将被替换的轨：最早点开且仍在播放的轨；没有记录时退到音量最低的活跃轨。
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
        guard !isPlaying else { return }
        ensureDefaultMixIfNeeded()
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            fadeTask?.cancel()
            fadeTask = nil
            fadeLevel = 1
            try ensureEngineRunning()
            for track in activeTracks where shouldPlay(track) {
                startPlayer(for: track)
            }
            applyVolumes()
            isPlaying = true
            rearmDeadlineIfNeeded()
        } catch {
            // 环境音是增强，不是依赖：音频会话被占用/路由异常时静默失败，不打断计时。
            isPlaying = false
        }
    }

    func stop() {
        fadeTask?.cancel()
        fadeTask = nil
        fadeLevel = 1
        for track in SoundTrack.allCases {
            stopPlayer(for: track)
        }
        isPlaying = false
        interruptedWhilePlaying = false
        applyVolumes()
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
                self.applyVolumes()
            }
            guard let self, !Task.isCancelled else { return }
            self.stop()
        }
    }

    // MARK: - 到点调度（锁屏/后台也能收尾）

    /// 登记 Deep Mode 的承诺时刻。引擎自己在 deadline - 30s 开始渐弱、到点停声并播完成提示；
    /// 不依赖前台 ticker——切后台/锁屏时前台任务会被取消，但音频保活让这个任务继续跑。
    func scheduleDeadline(_ deadline: Date?) {
        guard let deadline else {
            deadlineTask?.cancel()
            deadlineTask = nil
            self.deadline = nil
            // 保留 deadlineFired：紧接着的 completeDeepModeDeadline 仍要认得「已经收过尾」。
            return
        }
        // 同一个未触发的 deadline 且任务仍在跑：前后台切换 / load 会反复同步同一时刻，
        // 必须原样保留。重建任务会把 fadeLevel 重置回 1（正在渐弱的白噪音瞬间炸回 100%），
        // 也会丢掉已经走过的淡出进度。只有换了新 deadline 才重置并重建。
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

    /// 当前登记的承诺时刻（调试与测试可读）。
    var scheduledDeadline: Date? { deadline }

    /// 当前淡出电平（1 = 满音量，0 = 静音）；测试用于验证重复登记不重置淡出。
    var currentFadeLevel: Double { fadeLevel }

    /// deadline 后台任务被真正重建的次数；同一未触发 deadline 重复登记时不应变化。
    var deadlineTaskGeneration: Int { deadlineArmCount }

    /// 单测钩子：预置淡出电平，验证重复登记同一 deadline 不会把它重置回 100%。
    /// 不加 `#if DEBUG`：本仓 XcodeGen 工程未给 Debug 配 `DEBUG` 条件，加了单测会编译不到。
    func setFadeLevelForTesting(_ level: Double) {
        fadeLevel = min(1, max(0, level))
    }

    /// 前台收尾时调用：与后台到点调度共用同一次停止与提示音，避免响两次。
    func completeDeepModeDeadline() {
        if let deadline {
            fireDeadline(for: deadline)
        } else {
            guard !deadlineFired else { return }
            deadlineFired = true
            // 先起提示音再停环境音：chimeScheduled 会让 stopEngineIfIdle 保留引擎与会话，
            // 不在到点瞬间先停会话再重开，后台更稳。
            playCompletionChimeIfEnabled()
            stop()
        }
    }

    private func rearmDeadlineIfNeeded() {
        guard let deadline, !deadlineFired else { return }
        armDeadlineTask(for: deadline)
    }

    /// 单一的到点任务：先睡到 `deadline - 30s`，接着在同一个任务里线性淡出到 0，
    /// 最后紧接 `fireDeadline()` 停声并播完成提示音。
    /// 不再另起并行 fadeTask：两条 sleep 链会漂移，到点被硬切在残余音量上。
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
                    // 用户手动关了环境音：仍要等到点播提示音 / 收尾。
                    try? await Task.sleep(nanoseconds: Self.nanoseconds(fadeRemaining))
                    guard !Task.isCancelled, self.deadline == deadline, !self.deadlineFired else { return }
                }
            }
            self.fireDeadline(for: deadline)
        }
    }

    /// 最后 30s 渐弱（与到点停声同属 `deadlineTask`）：
    /// 从当前淡出电平（受剩余时间约束，避免重排时爆回 100%）线性降到 0。
    private func runDeadlineFade(for deadline: Date, over duration: TimeInterval) async {
        guard duration > 0 else {
            fadeLevel = 0
            applyVolumes()
            return
        }
        let timeBasedLevel = min(1, max(0, duration / Self.fadeDurationSeconds))
        let startLevel = min(fadeLevel, timeBasedLevel)
        fadeLevel = startLevel
        applyVolumes()
        let steps = max(1, Int(duration.rounded(.up)))
        let stepDuration = duration / Double(steps)
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: Self.nanoseconds(stepDuration))
            guard !Task.isCancelled, self.deadline == deadline, !deadlineFired else { return }
            self.fadeLevel = max(0, startLevel * (1 - Double(step) / Double(steps)))
            self.applyVolumes()
        }
    }

    private func fireDeadline(for deadline: Date) {
        guard self.deadline == deadline, !deadlineFired else { return }
        deadlineFired = true
        let pendingTask = deadlineTask
        deadlineTask = nil
        pendingTask?.cancel()
        // 先起提示音再停环境音：chimeScheduled 让引擎与会话保持活跃到提示音结束。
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
                reconcilePlayers()
            }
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
            reconcilePlayers()
        }
    }

    /// 点 chip 切换一轨：满员时不再静默失效，而是替换最早点开的活跃轨并打开新轨。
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
            reconcilePlayers()
        }
    }

    func setBinauralEnabled(_ on: Bool) {
        guard binauralEnabled != on else { return }
        binauralEnabled = on
        UserDefaults.standard.set(on, forKey: DefaultsKey.binaural)
        buffers[.pulse] = nil
        guard isPlaying, isTrackActive(.pulse), !reduceMotion else { return }
        stopPlayer(for: .pulse)
        startPlayer(for: .pulse)
        applyVolumes()
    }

    func toggleBinaural() {
        setBinauralEnabled(!binauralEnabled)
    }

    func setReduceMotion(_ on: Bool) {
        guard reduceMotion != on else { return }
        reduceMotion = on
        guard isPlaying else { return }
        reconcilePlayers()
    }

    // MARK: - 到点提示音（同一引擎）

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

    // MARK: - 引擎

    private enum SoundError: Error {
        case formatUnavailable
    }

    private func configureSessionIfNeeded() throws {
        let session = AVAudioSession.sharedInstance()
        if !sessionConfigured {
            // .playback：支持锁屏/后台续播（配合 UIBackgroundModes audio）；
            // .mixWithOthers：不抢用户正在放的音乐。
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            sessionConfigured = true
        }
        try session.setActive(true)
    }

    private func configureGraphIfNeeded() throws {
        guard !prepared else { return }
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 1),
              let stereo = AVAudioFormat(standardFormatWithSampleRate: Self.sampleRate, channels: 2)
        else { throw SoundError.formatUnavailable }

        for track in SoundTrack.allCases {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: track == .pulse ? stereo : mono)
            players[track] = player
        }
        engine.attach(chimePlayer)
        engine.connect(chimePlayer, to: engine.mainMixerNode, format: mono)
        engine.mainMixerNode.outputVolume = Self.masterGain
        chimePlayer.volume = Self.chimeGain
        prepared = true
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

    private func shouldPlay(_ track: SoundTrack) -> Bool {
        if reduceMotion && track == .pulse { return false }
        return isTrackActive(track)
    }

    private func reconcilePlayers() {
        guard prepared else { return }
        for track in SoundTrack.allCases {
            if shouldPlay(track) {
                startPlayer(for: track)
            } else {
                stopPlayer(for: track)
            }
        }
        applyVolumes()
    }

    private func startPlayer(for track: SoundTrack) {
        guard let player = players[track], let buffer = buffer(for: track) else { return }
        if !scheduledTracks.contains(track) {
            player.stop()
            player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
            scheduledTracks.insert(track)
        }
        if !player.isPlaying {
            player.play()
        }
    }

    private func stopPlayer(for track: SoundTrack) {
        players[track]?.stop()
        scheduledTracks.remove(track)
    }

    private func applyVolumes() {
        guard prepared else { return }
        let fade = Float(fadeLevel)
        for track in SoundTrack.allCases {
            let muted = reduceMotion && track == .pulse
            let value = muted ? 0 : (trackVolumes[track] ?? 0) * Double(fade)
            players[track]?.volume = Float(value)
        }
        engine.mainMixerNode.outputVolume = Self.masterGain
        chimePlayer.volume = Self.chimeGain
    }

    private func buffer(for track: SoundTrack) -> AVAudioPCMBuffer? {
        if let cached = buffers[track] { return cached }
        let buffer: AVAudioPCMBuffer?
        switch track {
        case .rain:
            buffer = Self.makeRainBuffer(sampleRate: Self.sampleRate)
        case .brown:
            buffer = Self.makeBrownBuffer(sampleRate: Self.sampleRate)
        case .wind:
            buffer = Self.makeWindBuffer(sampleRate: Self.sampleRate)
        case .fireplace:
            buffer = Self.makeFireplaceBuffer(sampleRate: Self.sampleRate)
        case .pulse:
            buffer = Self.makePulseBuffer(
                sampleRate: Self.sampleRate,
                bpm: Self.pulseBPM,
                beats: 2,
                binaural: binauralEnabled
            )
        }
        buffers[track] = buffer
        return buffer
    }

    private func scheduleChimeCleanup() {
        chimeCleanupTask?.cancel()
        chimeCleanupTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard let self, !Task.isCancelled else { return }
            self.chimePlayer.stop()
            self.chimeScheduled = false
            self.chimeCleanupTask = nil
            self.stopEngineIfIdle()
        }
    }

    private func stopEngineIfIdle() {
        guard !isPlaying, !chimeScheduled else { return }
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
        for track in SoundTrack.allCases {
            stopPlayer(for: track)
        }
        isPlaying = false
        if engine.isRunning {
            engine.stop()
        }
    }

    private func resumeAfterInterruption() {
        guard !isPlaying, activeTrackCount > 0 else { return }
        do {
            try configureSessionIfNeeded()
            try configureGraphIfNeeded()
            try ensureEngineRunning()
            fadeLevel = 1
            for track in activeTracks where shouldPlay(track) {
                startPlayer(for: track)
            }
            applyVolumes()
            isPlaying = true
            rearmDeadlineIfNeeded()
        } catch {
            isPlaying = false
        }
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        guard SoundSessionPolicy.shouldStopForRouteChange(reasonRaw: reasonRaw) else { return }
        guard isPlaying else { return }
        stop()
    }

    // MARK: - 合成（无资源文件）

    /// 确定性伪随机，保证缓冲内容可复现、测试不飘。
    private struct SeededRandom {
        private var state: UInt64

        init(seed: UInt64) { state = seed }

        mutating func nextUnit() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53)
        }

        mutating func nextSigned() -> Double {
            nextUnit() * 2 - 1
        }
    }

    private nonisolated static func edgeGain(_ t: Double, _ duration: Double, fade: Double) -> Double {
        min(1, max(0, min(t, duration - t) / fade))
    }

    private nonisolated static func normalize(
        _ channel: UnsafeMutablePointer<Float>,
        frameCount: Int,
        peak target: Float
    ) {
        var peak: Float = 0
        for frame in 0..<frameCount {
            peak = max(peak, abs(channel[frame]))
        }
        guard peak > 0.0001 else { return }
        let scale = target / peak
        for frame in 0..<frameCount {
            channel[frame] *= scale
        }
    }

    /// 雨声：Paul Kellet 粉红噪声 → 低通柔化 → 缓慢起伏 + 稀疏雨滴，首尾淡入淡出防爆音。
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
        let count = Int(frameCount)
        var rng = SeededRandom(seed: 0x5EED_1A11)

        // 随机雨滴：短促的衰减正弦「嘀嗒」，分散在 4s 缓冲里。
        var droplets = [Double](repeating: 0, count: count)
        let dropCount = max(2, Int(duration * 5))
        for _ in 0..<dropCount {
            let startTime = 0.05 + rng.nextUnit() * max(0.1, duration - 0.3)
            let startFrame = Int(startTime * sampleRate)
            let length = Int(sampleRate * 0.045)
            let frequency = 900 + rng.nextUnit() * 1400
            let gain = 0.05 + rng.nextUnit() * 0.07
            let decay = 55 + rng.nextUnit() * 35
            for i in 0..<length where startFrame + i < count {
                let t = Double(i) / sampleRate
                droplets[startFrame + i] += sin(2 * .pi * frequency * t) * exp(-t * decay) * gain
            }
        }

        var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0
        var lowpass = 0.0
        let fadeDuration = 0.03

        for frame in 0..<count {
            let t = Double(frame) / sampleRate
            let white = rng.nextSigned()

            b0 = 0.99886 * b0 + white * 0.0555179
            b1 = 0.99332 * b1 + white * 0.0750759
            b2 = 0.96900 * b2 + white * 0.1538520
            b3 = 0.86650 * b3 + white * 0.3104856
            b4 = 0.55000 * b4 + white * 0.5329522
            b5 = -0.7616 * b5 - white * 0.0168980
            let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
            b6 = white * 0.115926

            lowpass += 0.22 * (pink - lowpass)
            let swell = 1.0 + 0.12 * sin(2 * .pi * 2 * t / duration)
            let edge = edgeGain(t, duration, fade: fadeDuration)
            let sample = (lowpass * 2.2 * swell + droplets[frame]) * edge
            channel[frame] = Float(max(-1, min(1, sample)))
        }
        normalize(channel, frameCount: count, peak: 0.55)
        return buffer
    }

    /// 褐噪声：二阶积分+低通，低沉连续，无雨滴高频。
    nonisolated static func makeBrownBuffer(
        sampleRate: Double = 44_100,
        duration: Double = 4.0
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        let count = Int(frameCount)
        var rng = SeededRandom(seed: 0xB0B0_0001)
        var integrator = 0.0
        var stage2 = 0.0

        for frame in 0..<count {
            let t = Double(frame) / sampleRate
            let white = rng.nextSigned()
            integrator = (integrator + 0.02 * white) * 0.996
            stage2 += 0.12 * (integrator - stage2)
            let swell = 1.0 + 0.08 * sin(2 * .pi * t / duration)
            let edge = edgeGain(t, duration, fade: 0.04)
            channel[frame] = Float(stage2 * 4.5 * swell * edge)
        }
        normalize(channel, frameCount: count, peak: 0.5)
        return buffer
    }

    /// 风：状态变量带通噪声 + 缓慢 LFO 呼吸（中心频率与音量一起起伏）。
    nonisolated static func makeWindBuffer(
        sampleRate: Double = 44_100,
        duration: Double = 6.0
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        let count = Int(frameCount)
        var rng = SeededRandom(seed: 0x5749_4E44)
        var low = 0.0
        var band = 0.0
        let q = 0.35

        for frame in 0..<count {
            let t = Double(frame) / sampleRate
            let lfo = 0.5 + 0.5 * sin(2 * .pi * 2 * t / duration - .pi / 2)
            let cutoff = 240.0 + 380.0 * lfo
            let f = 2 * sin(.pi * cutoff / sampleRate)
            let white = rng.nextSigned()
            let high = white - low - q * band
            band += f * high
            low += f * band
            let breath = 0.35 + 0.65 * lfo
            let edge = edgeGain(t, duration, fade: 0.05)
            channel[frame] = Float(band * breath * edge)
        }
        normalize(channel, frameCount: count, peak: 0.5)
        return buffer
    }

    /// 壁炉 / 怀表：低频炉火底噪 + 稀疏爆裂声 + 60 BPM 交替滴答（呼应 Watch escapement）。
    nonisolated static func makeFireplaceBuffer(
        sampleRate: Double = 44_100,
        duration: Double = 4.0
    ) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channel = buffer.floatChannelData?[0]
        else { return nil }

        buffer.frameLength = frameCount
        let count = Int(frameCount)
        var rng = SeededRandom(seed: 0xF1AE_0001)
        var samples = [Double](repeating: 0, count: count)
        var bed = 0.0

        for frame in 0..<count {
            let white = rng.nextSigned()
            bed += 0.03 * (white - bed)
            samples[frame] += bed * 0.9
        }

        let crackleCount = max(4, Int(duration * 9))
        for _ in 0..<crackleCount {
            let startFrame = Int(rng.nextUnit() * Double(max(1, count - 1_400)))
            let length = 300 + Int(rng.nextUnit() * 900)
            let gain = 0.08 + rng.nextUnit() * 0.22
            let decay = 28 + rng.nextUnit() * 55
            let useNoise = rng.nextUnit() > 0.5
            for i in 0..<length where startFrame + i < count {
                let t = Double(i) / sampleRate
                let noise = rng.nextSigned()
                let impulse = useNoise ? noise : sin(2 * .pi * 2600 * t) * 0.8 + noise * 0.2
                samples[startFrame + i] += impulse * exp(-t * decay) * gain
            }
        }

        let beatLength = 60.0 / pulseBPM
        let tickStart = 0.4
        let tickLength = Int(sampleRate * 0.03)
        var tick = 0
        while tickStart + Double(tick) * beatLength < duration - 0.05 {
            let startFrame = Int((tickStart + Double(tick) * beatLength) * sampleRate)
            let frequency = tick % 2 == 0 ? 1_500.0 : 1_150.0
            let gain = 0.07
            for i in 0..<tickLength where startFrame + i < count {
                let t = Double(i) / sampleRate
                samples[startFrame + i] += sin(2 * .pi * frequency * t) * exp(-t * 90) * gain
            }
            tick += 1
        }

        for frame in 0..<count {
            let t = Double(frame) / sampleRate
            let edge = edgeGain(t, duration, fade: 0.02)
            channel[frame] = Float(max(-1, min(1, samples[frame] * edge)))
        }
        normalize(channel, frameCount: count, peak: 0.5)
        return buffer
    }

    /// 60 BPM 柔和脉冲：立体声。默认左右同频 100Hz；`binaural == true` 时右耳 +10Hz
    /// （双耳节拍仅耳机可听，扬声器只会混成轻微拍频）。每拍 1 秒、末拍衰减到接近零。
    nonisolated static func makePulseBuffer(
        sampleRate: Double = 44_100,
        bpm: Double = 60,
        beats: Int = 2,
        binaural: Bool = false
    ) -> AVAudioPCMBuffer? {
        guard bpm > 0, beats > 0 else { return nil }
        let beatLength = 60.0 / bpm
        let duration = beatLength * Double(beats)
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let left = buffer.floatChannelData?[0],
              let right = buffer.floatChannelData?[1]
        else { return nil }

        buffer.frameLength = frameCount
        let attack = 0.02
        let amplitude = 0.16
        let leftHz = pulseCarrierHz
        let rightHz = binaural ? pulseCarrierHz + binauralBeatHz : pulseCarrierHz

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let phase = t.truncatingRemainder(dividingBy: beatLength)
            let envelope: Double
            if phase < attack {
                envelope = phase / attack
            } else {
                envelope = exp(-(phase - attack) * 11)
            }
            left[frame] = Float(sin(2 * .pi * leftHz * t) * envelope * amplitude)
            right[frame] = Float(sin(2 * .pi * rightHz * t) * envelope * amplitude)
        }
        return buffer
    }

    /// 到点提示音：600ms 的 180Hz 正弦，带 8ms 起音与指数衰减，避免爆音。
    nonisolated static func makeChimeBuffer(sampleRate: Double = 44_100) -> AVAudioPCMBuffer? {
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
                envelope = exp(-(t - attack) * 7.5)
            }
            channel[frame] = Float(sin(2 * .pi * frequency * t) * envelope * 0.5)
        }
        return buffer
    }
}
