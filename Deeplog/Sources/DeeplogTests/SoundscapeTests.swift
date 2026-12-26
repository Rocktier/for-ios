import XCTest
import AVFoundation
@testable import DeeplogApp

/// 声音引擎的机器可验部分：提示音默认关、5 轨合成缓冲非静音且峰值受控、
/// 双耳节拍左右耳频率差、以及打断/拔耳机策略映射。
///
/// 真实听感（音量、音色是否招人烦）仍要真机；这里守的是「静音回归 / 削波 / 映射写反」。
@MainActor
final class SoundscapeTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.completionChime)
    }

    override func tearDownWithError() throws {
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.completionChime)
        try super.tearDownWithError()
    }

    /// 单例引擎在用例间共享：把 deadline、Pro 状态与 5 轨音量清回基线，
    /// 避免上一条用例留下的轨序 / 锁定状态影响下一条。
    /// 只能在 `@MainActor` 用例方法内调用——`setUpWithError`/`tearDownWithError`
    /// 是非隔离覆盖，从那里调会报 "Sending 'self' risks causing data races"。
    private func resetAmbientState() {
        let engine = AmbientSoundEngine.shared
        engine.scheduleDeadline(nil)
        engine.setProUnlocked(true)
        for track in SoundTrack.allCases {
            engine.setTrackVolume(0, for: track)
        }
    }

    // MARK: - 到点提示音

    func testCompletionChimeDefaultSwitchIsOff() {
        XCTAssertFalse(
            AmbientSoundEngine.isCompletionChimeEnabled,
            "提示音默认必须关：计时器突然出声是最招人烦的失礼"
        )
    }

    func testCompletionChimeSwitchIsReadFromDefaults() {
        UserDefaults.standard.set(true, forKey: AmbientSoundEngine.DefaultsKey.completionChime)
        XCTAssertTrue(AmbientSoundEngine.isCompletionChimeEnabled)

        UserDefaults.standard.set(false, forKey: AmbientSoundEngine.DefaultsKey.completionChime)
        XCTAssertFalse(AmbientSoundEngine.isCompletionChimeEnabled)
    }

    func testChimeBufferIsNonSilent() throws {
        let buffer = try XCTUnwrap(AmbientSoundEngine.makeChimeBuffer(), "合成缓冲不能为 nil")
        let sampleRate = buffer.format.sampleRate
        XCTAssertEqual(sampleRate, 44_100, accuracy: 0.5)

        let duration = Double(buffer.frameLength) / sampleRate
        XCTAssertEqual(duration, 0.6, accuracy: 0.01, "一条清响应当约 600ms，太长会拖住收尾手感")

        let channel = try XCTUnwrap(buffer.floatChannelData?[0], "缺少单声道数据")
        var peak: Float = 0
        for frame in 0..<Int(buffer.frameLength) {
            peak = max(peak, abs(channel[frame]))
        }
        XCTAssertGreaterThan(peak, 0.05, "峰值接近 0 等于静音回归")
        XCTAssertLessThanOrEqual(peak, 0.5 + 0.001, "包络上限 0.5，超过会削波")
    }

    func testPlayCompletionChimeIfEnabledStaysSilentAndSafeWhenOff() {
        // 开关关着：不建音频会话、不启动引擎，纯 no-op，绝不能崩
        AmbientSoundEngine.shared.playCompletionChimeIfEnabled()
        XCTAssertFalse(AmbientSoundEngine.isCompletionChimeEnabled)
    }

    // MARK: - 五轨合成

    private func assertBuffer(
        _ buffer: AVAudioPCMBuffer?,
        channels: Int,
        duration: Double,
        peak: Float,
        peakAccuracy: Float,
        label: String
    ) throws {
        let buffer = try XCTUnwrap(buffer, "\(label) 合成缓冲不能为 nil")
        XCTAssertEqual(Int(buffer.format.channelCount), channels, "\(label) 声道数")
        XCTAssertEqual(buffer.format.sampleRate, 44_100, accuracy: 0.5, "\(label) 采样率")
        XCTAssertEqual(
            Double(buffer.frameLength) / buffer.format.sampleRate,
            duration,
            accuracy: 0.02,
            "\(label) 时长"
        )
        guard let data = buffer.floatChannelData else {
            return XCTFail("\(label) 缺少浮点数据")
        }
        for c in 0..<channels {
            var observedPeak: Float = 0
            for frame in 0..<Int(buffer.frameLength) {
                let value = data[c][frame]
                XCTAssertTrue(value.isFinite, "\(label) 第 \(frame) 帧出现 NaN/Inf")
                observedPeak = max(observedPeak, abs(value))
            }
            XCTAssertGreaterThan(observedPeak, 0.05, "\(label) 峰值接近 0 等于静音回归")
            XCTAssertEqual(observedPeak, peak, accuracy: peakAccuracy, "\(label) 峰值应收敛到目标，防削波")
            if channels == 1 {
                XCTAssertEqual(abs(data[c][0]), 0, accuracy: 0.001, "\(label) 首帧应淡入到 0，防循环爆音")
            }
        }
    }

    func testRainBufferIsNonSilentAndBounded() throws {
        try assertBuffer(
            AmbientSoundEngine.makeRainBuffer(),
            channels: 1,
            duration: 4.0,
            peak: 0.55,
            peakAccuracy: 0.02,
            label: "Rain"
        )
    }

    func testBrownBufferIsNonSilentAndBounded() throws {
        try assertBuffer(
            AmbientSoundEngine.makeBrownBuffer(),
            channels: 1,
            duration: 4.0,
            peak: 0.5,
            peakAccuracy: 0.02,
            label: "Brown"
        )
    }

    func testWindBufferIsNonSilentAndBounded() throws {
        try assertBuffer(
            AmbientSoundEngine.makeWindBuffer(),
            channels: 1,
            duration: 6.0,
            peak: 0.5,
            peakAccuracy: 0.02,
            label: "Wind"
        )
    }

    func testFireplaceBufferIsNonSilentAndBounded() throws {
        try assertBuffer(
            AmbientSoundEngine.makeFireplaceBuffer(),
            channels: 1,
            duration: 4.0,
            peak: 0.5,
            peakAccuracy: 0.02,
            label: "Fireplace"
        )
    }

    func testPulseBufferHasExpectedShape() throws {
        let buffer = try XCTUnwrap(
            AmbientSoundEngine.makePulseBuffer(sampleRate: 44_100, bpm: 60, beats: 2, binaural: false)
        )
        XCTAssertEqual(Int(buffer.format.channelCount), 2, "Soft Pulse 必须是立体声（双耳节拍需要左右独立声道）")
        XCTAssertEqual(Double(buffer.frameLength) / 44_100, 2.0, accuracy: 0.01)
        let left = try XCTUnwrap(buffer.floatChannelData?[0])
        let right = try XCTUnwrap(buffer.floatChannelData?[1])
        var peak: Float = 0
        var maxDiff: Float = 0
        for frame in 0..<Int(buffer.frameLength) {
            peak = max(peak, abs(left[frame]))
            maxDiff = max(maxDiff, abs(left[frame] - right[frame]))
        }
        XCTAssertGreaterThan(peak, 0.05, "脉冲不能是静音")
        XCTAssertLessThanOrEqual(peak, 0.16 + 0.001, "脉冲振幅上限 0.16")
        XCTAssertEqual(maxDiff, 0, accuracy: 0.0001, "关闭双耳节拍时左右声道必须一致")
    }

    func testBinauralPulseSeparatesChannelsByTenHertz() throws {
        let mono = try XCTUnwrap(AmbientSoundEngine.makePulseBuffer(bpm: 60, beats: 2, binaural: false))
        let binaural = try XCTUnwrap(AmbientSoundEngine.makePulseBuffer(bpm: 60, beats: 2, binaural: true))
        let monoLeft = try XCTUnwrap(mono.floatChannelData?[0])
        let binauralLeft = try XCTUnwrap(binaural.floatChannelData?[0])
        let binauralRight = try XCTUnwrap(binaural.floatChannelData?[1])

        var maxLeftDiff: Float = 0
        var maxStereoDiff: Float = 0
        for frame in 0..<min(Int(mono.frameLength), Int(binaural.frameLength)) {
            maxLeftDiff = max(maxLeftDiff, abs(monoLeft[frame] - binauralLeft[frame]))
            maxStereoDiff = max(maxStereoDiff, abs(binauralLeft[frame] - binauralRight[frame]))
        }
        XCTAssertEqual(maxLeftDiff, 0, accuracy: 0.0001, "开启双耳节拍不应改变左耳载波")
        XCTAssertGreaterThan(maxStereoDiff, 0.05, "右耳应偏移 10 Hz（Δf = 10 Hz）")
        XCTAssertEqual(AmbientSoundEngine.binauralBeatHz, 10, accuracy: 0.0001)
    }

    // MARK: - 会话策略

    func testInterruptionEventMapping() {
        let began = AVAudioSession.InterruptionType.began.rawValue
        let ended = AVAudioSession.InterruptionType.ended.rawValue
        let resume = AVAudioSession.InterruptionOptions.shouldResume.rawValue

        XCTAssertEqual(
            SoundSessionPolicy.interruptionEvent(typeRaw: began, optionsRaw: nil),
            .began
        )
        XCTAssertEqual(
            SoundSessionPolicy.interruptionEvent(typeRaw: ended, optionsRaw: resume),
            .ended(shouldResume: true)
        )
        XCTAssertEqual(
            SoundSessionPolicy.interruptionEvent(typeRaw: ended, optionsRaw: 0),
            .ended(shouldResume: false)
        )
        XCTAssertNil(SoundSessionPolicy.interruptionEvent(typeRaw: nil, optionsRaw: nil))
        XCTAssertNil(SoundSessionPolicy.interruptionEvent(typeRaw: 9_999, optionsRaw: nil))
    }

    func testRouteChangeStopsOnlyWhenOldDeviceUnavailable() {
        XCTAssertTrue(SoundSessionPolicy.shouldStopForRouteChange(
            reasonRaw: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
        ))
        XCTAssertFalse(SoundSessionPolicy.shouldStopForRouteChange(
            reasonRaw: AVAudioSession.RouteChangeReason.newDeviceAvailable.rawValue
        ))
        XCTAssertFalse(SoundSessionPolicy.shouldStopForRouteChange(reasonRaw: nil))
        XCTAssertFalse(SoundSessionPolicy.shouldStopForRouteChange(reasonRaw: 9_999))
    }

    // MARK: - 轨道与预设约束

    func testFreeTracksAndPresetIntegrity() {
        XCTAssertTrue(SoundTrack.rain.isPro == false)
        XCTAssertTrue(SoundTrack.brown.isPro == false)
        for track in [SoundTrack.wind, .fireplace, .pulse] {
            XCTAssertTrue(track.isPro, "\(track.rawValue) 应为 Pro 轨")
        }
        XCTAssertEqual(SoundScenePreset.all.count, 4, "4 张 dl-scene-* 插画对应 4 个场景")
        for preset in SoundScenePreset.all {
            XCTAssertTrue(preset.artName.hasPrefix("dl-scene-"), "预设必须复用既有场景插画")
            XCTAssertFalse(preset.mix.isEmpty)
            XCTAssertLessThanOrEqual(
                preset.mix.count,
                SoundTrack.proMixLimit,
                "预设超过 3 轨会触顶"
            )
            for (track, volume) in preset.mix {
                XCTAssertTrue((0...1).contains(volume), "\(preset.id) 的 \(track.rawValue) 音量越界")
            }
        }
        XCTAssertEqual(Set(SoundScenePreset.all.map(\.artName)).count, 4, "4 张插画各用一次")
    }

    // MARK: - 混音逻辑（纯逻辑 / 单例状态机回归）

    func testClampedVolume() {
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0), 0, accuracy: 0.0001)
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(-2), 0, accuracy: 0.0001, "负值视为关闭")
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0.001), 0, accuracy: 0.0001, "≤0.001 等价于关闭")
        XCTAssertEqual(
            AmbientSoundEngine.clampedVolume(0.02),
            AmbientSoundEngine.minimumTrackVolume,
            accuracy: 0.0001,
            "低于下限的非零音量应抬到 0.05，滑块拖 0 不会误删轨"
        )
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0.4), 0.4, accuracy: 0.0001)
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(5), 1, accuracy: 0.0001, "超过 1 必须钳制")
    }

    func testReplacementCandidatePicksEarliestActivatedTrack() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setTrackVolume(0.30, for: .rain)
        engine.setTrackVolume(0.40, for: .brown)
        engine.setTrackVolume(0.90, for: .wind)
        XCTAssertEqual(engine.replacementCandidate(), .rain, "应替换最早点开的活跃轨，而不是音量最低的轨")

        engine.setTrackVolume(0, for: .rain)
        engine.setTrackVolume(0.25, for: .fireplace)
        XCTAssertEqual(engine.replacementCandidate(), .brown, "最早轨被关掉后，应由下一个最早点开的轨接替")
    }

    func testProMixFullReplacementSwapsEarliestTrack() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setProUnlocked(true)
        XCTAssertTrue(engine.toggleTrack(.rain))
        XCTAssertTrue(engine.toggleTrack(.brown))
        XCTAssertTrue(engine.toggleTrack(.wind))
        XCTAssertEqual(engine.activeTrackCount, SoundTrack.proMixLimit)

        XCTAssertTrue(engine.toggleTrack(.fireplace))
        XCTAssertEqual(engine.activeTrackCount, SoundTrack.proMixLimit, "满员替换后仍应停在 3 轨上限")
        XCTAssertFalse(engine.isTrackActive(.rain), "满员替换应关掉最早点开的 rain")
        XCTAssertTrue(engine.isTrackActive(.brown))
        XCTAssertTrue(engine.isTrackActive(.wind))
        XCTAssertTrue(engine.isTrackActive(.fireplace))
    }

    func testFreePlanLockedTrackIsRejectedWithoutReplacingOpenTracks() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setProUnlocked(false)
        XCTAssertTrue(engine.toggleTrack(.rain))
        XCTAssertTrue(engine.toggleTrack(.brown))
        XCTAssertEqual(engine.activeTrackCount, SoundTrack.freeMixLimit)

        XCTAssertFalse(engine.toggleTrack(.wind), "免费版点击 Pro 轨必须被拒绝，不能替换已开的免费轨")
        XCTAssertFalse(engine.isTrackActive(.wind))
        XCTAssertTrue(engine.isTrackActive(.rain))
        XCTAssertTrue(engine.isTrackActive(.brown))
    }

    func testScheduleDeadlineIsIdempotentAndDoesNotResetFade() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        let deadline = Date().addingTimeInterval(120)
        engine.scheduleDeadline(deadline)
        XCTAssertEqual(engine.scheduledDeadline, deadline)
        let generation = engine.deadlineTaskGeneration
        XCTAssertGreaterThan(generation, 0)

        engine.setFadeLevelForTesting(0.42)
        // 前后台切换 / load 会反复同步同一个 deadline：不得重建任务，也不得把淡出炸回 1。
        engine.scheduleDeadline(deadline)
        XCTAssertEqual(engine.deadlineTaskGeneration, generation, "同一未触发 deadline 不应重建后台任务")
        XCTAssertEqual(
            engine.currentFadeLevel,
            0.42,
            accuracy: 0.0001,
            "重复登记不能把正在淡出的音量重置回 100%"
        )

        // 换了新 deadline 才允许重建，并从满音量重新开始。
        let later = deadline.addingTimeInterval(60)
        engine.scheduleDeadline(later)
        XCTAssertNotEqual(engine.deadlineTaskGeneration, generation)
        XCTAssertEqual(engine.currentFadeLevel, 1, accuracy: 0.0001)
        XCTAssertEqual(engine.scheduledDeadline, later)

        engine.scheduleDeadline(nil)
        XCTAssertNil(engine.scheduledDeadline)
    }
}
