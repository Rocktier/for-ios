import XCTest
import AVFoundation
import DeeplogCore
@testable import DeeplogApp

/// 声音引擎的机器可验部分：提示音默认关、6 轨实时流式立体声 DSP 合成非静音/无 NaN/无削波/真立体声相关度 < 0.95、
/// 连续 20 秒非周期重复、三谐波问表提示音（Minute Repeater）、Reduce Motion 不静音音频、以及打断/拔耳机策略映射。
@MainActor
final class SoundscapeTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.completionChime)
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.flowDrift)
    }

    override func tearDownWithError() throws {
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.completionChime)
        UserDefaults.standard.removeObject(forKey: AmbientSoundEngine.DefaultsKey.flowDrift)
        try super.tearDownWithError()
    }

    private func resetAmbientState() {
        let engine = AmbientSoundEngine.shared
        engine.stopPreview()
        engine.scheduleDeadline(nil)
        engine.setProUnlocked(true)
        engine.setReduceMotion(false)
        for track in SoundTrack.allCases {
            engine.setTrackVolume(0, for: track)
        }
    }

    // MARK: - 问表到点提示音（Minute Repeater）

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

    func testMinuteRepeaterChimeIsStereoBoundedAndNonSilent() throws {
        let buffer = try XCTUnwrap(AmbientSoundEngine.makeChimeBuffer(), "合成缓冲不能为 nil")
        let sampleRate = buffer.format.sampleRate
        XCTAssertEqual(sampleRate, 44_100, accuracy: 0.5)
        XCTAssertEqual(Int(buffer.format.channelCount), 2, "问表提示音为立体声金属音簧")

        let duration = Double(buffer.frameLength) / sampleRate
        XCTAssertGreaterThanOrEqual(duration, 0.9)
        XCTAssertLessThanOrEqual(duration, 1.4)

        let leftPtr = try XCTUnwrap(buffer.floatChannelData?[0])
        let rightPtr = try XCTUnwrap(buffer.floatChannelData?[1])
        let count = Int(buffer.frameLength)
        var left = [Float](repeating: 0, count: count)
        var right = [Float](repeating: 0, count: count)
        var peak: Float = 0
        for i in 0..<count {
            let l = leftPtr[i]
            let r = rightPtr[i]
            XCTAssertTrue(l.isFinite && r.isFinite, "问表音出现 NaN/Inf")
            peak = max(peak, max(abs(l), abs(r)))
            left[i] = l
            right[i] = r
        }
        XCTAssertGreaterThan(peak, 0.08, "峰值接近 0 等于静音回归")
        XCTAssertLessThanOrEqual(peak, 1.0, "不得削波")
        let corr = abs(SoundscapeDSP.pearsonCorrelation(left: left, right: right))
        XCTAssertLessThan(corr, 0.95, "问表音应有自然立体声空间感，相关度 \(corr)")
    }

    func testPlayCompletionChimeIfEnabledStaysSilentAndSafeWhenOff() {
        AmbientSoundEngine.shared.playCompletionChimeIfEnabled()
        XCTAssertFalse(AmbientSoundEngine.isCompletionChimeEnabled)
    }

    // MARK: - 六轨实时流式立体声 DSP 门禁（10s 安全 + 真立体声 + 20s 无周期断层）

    func testAllSixTracks10SecondStereoDSPSafety() throws {
        for kind in SoundTrackKind.allCases {
            let rendered = SoundscapeDSP.renderTrack(kind, seconds: 10.0, sampleRate: 44_100, binaural: false)
            XCTAssertEqual(rendered.left.count, 441_000, "\(kind.rawValue) 10 秒采样数")
            var peakL: Float = 0
            var peakR: Float = 0
            for i in 0..<rendered.left.count {
                let l = rendered.left[i]
                let r = rendered.right[i]
                XCTAssertTrue(l.isFinite && r.isFinite, "\(kind.rawValue) 出现 NaN/Inf")
                peakL = max(peakL, abs(l))
                peakR = max(peakR, abs(r))
            }
            XCTAssertGreaterThan(peakL, 0.03, "\(kind.rawValue) 左声道不得静音")
            XCTAssertGreaterThan(peakR, 0.03, "\(kind.rawValue) 右声道不得静音")
            XCTAssertLessThanOrEqual(peakL, 1.0, "\(kind.rawValue) 左声道不得削波")
            XCTAssertLessThanOrEqual(peakR, 1.0, "\(kind.rawValue) 右声道不得削波")

            let corr = abs(SoundscapeDSP.pearsonCorrelation(left: rendered.left, right: rendered.right))
            XCTAssertLessThan(corr, 0.95, "\(kind.rawValue) 必须为真立体声（|corr| = \(corr)）")
        }
    }

    func testStreaming20SecondsIsNonRepeatingAcrossAllTracks() {
        for kind in SoundTrackKind.allCases {
            let rendered = SoundscapeDSP.renderTrack(kind, seconds: 20.0, sampleRate: 22_050, binaural: false)
            let half = rendered.left.count / 2
            var maxDiff: Float = 0
            for i in 0..<half {
                maxDiff = max(maxDiff, abs(rendered.left[i] - rendered.left[i + half]))
            }
            XCTAssertGreaterThan(maxDiff, 0.005, "\(kind.rawValue) 连续 20 秒不得硬循环重复")
        }
    }

    func testBinauralPulseSeparatesChannelsByTenHertz() throws {
        let regular = try XCTUnwrap(AmbientSoundEngine.makePulseBuffer(bpm: 60, beats: 2, binaural: false))
        let binaural = try XCTUnwrap(AmbientSoundEngine.makePulseBuffer(bpm: 60, beats: 2, binaural: true))
        let regRight = try XCTUnwrap(regular.floatChannelData?[1])
        let binRight = try XCTUnwrap(binaural.floatChannelData?[1])

        var maxDiff: Float = 0
        for frame in 0..<min(Int(regular.frameLength), Int(binaural.frameLength)) {
            maxDiff = max(maxDiff, abs(regRight[frame] - binRight[frame]))
        }
        XCTAssertGreaterThan(maxDiff, 0.05, "开启 10Hz 双耳节拍后右耳波形必须明显变化")
        XCTAssertEqual(AmbientSoundEngine.binauralBeatHz, 10, accuracy: 0.0001)
    }

    func testReduceMotionDoesNotMutePulseAudioEnergy() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setTrackVolume(0.40, for: .pulse)
        let energyNormal = engine.mixEnergy
        engine.setReduceMotion(true)
        let energyReduced = engine.mixEnergy
        XCTAssertEqual(energyNormal, energyReduced, accuracy: 0.0001, "减弱动态效果只停视觉波形动画，不得静音听觉 Soft Pulse")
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
        XCTAssertEqual(SoundTrack.allCases.count, 6, "2.0 共 6 条实时流式音轨（含 Escapement）")
        XCTAssertFalse(SoundTrack.rain.isPro, "免费只开放 Rain")
        for track in [SoundTrack.brown, .wind, .fireplace, .pulse, .escapement] {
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
        let watchPreset = SoundScenePreset.all.first { $0.id == "watch-escapement" }
        XCTAssertNotNil(watchPreset?.mix[.escapement], "watch-escapement 预设应包含 Escapement 轨")
    }

    // MARK: - 混音逻辑（纯逻辑 / 单例状态机回归）

    func testClampedVolume() {
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0), 0, accuracy: 0.0001)
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(-2), 0, accuracy: 0.0001)
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0.001), 0, accuracy: 0.0001)
        XCTAssertEqual(
            AmbientSoundEngine.clampedVolume(0.02),
            AmbientSoundEngine.minimumTrackVolume,
            accuracy: 0.0001
        )
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(0.4), 0.4, accuracy: 0.0001)
        XCTAssertEqual(AmbientSoundEngine.clampedVolume(5), 1, accuracy: 0.0001)
    }

    func testReplacementCandidatePicksEarliestActivatedTrack() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setTrackVolume(0.30, for: .rain)
        engine.setTrackVolume(0.40, for: .brown)
        engine.setTrackVolume(0.90, for: .wind)
        XCTAssertEqual(engine.replacementCandidate(), .rain)

        engine.setTrackVolume(0, for: .rain)
        engine.setTrackVolume(0.25, for: .escapement)
        XCTAssertEqual(engine.replacementCandidate(), .brown)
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

        XCTAssertTrue(engine.toggleTrack(.escapement))
        XCTAssertEqual(engine.activeTrackCount, SoundTrack.proMixLimit)
        XCTAssertFalse(engine.isTrackActive(.rain))
        XCTAssertTrue(engine.isTrackActive(.brown))
        XCTAssertTrue(engine.isTrackActive(.wind))
        XCTAssertTrue(engine.isTrackActive(.escapement))
    }

    func testFreePlanLockedTrackIsRejectedWithoutReplacingOpenTracks() {
        resetAmbientState()
        defer { resetAmbientState() }
        let engine = AmbientSoundEngine.shared
        engine.setProUnlocked(false)
        XCTAssertTrue(engine.toggleTrack(.rain))
        XCTAssertFalse(engine.toggleTrack(.brown), "免费版点击 Pro 轨 Brown noise 必须被拒绝")
        XCTAssertEqual(engine.activeTrackCount, 1)
        XCTAssertEqual(engine.activeTrackCount, SoundTrack.freeMixLimit)

        XCTAssertFalse(engine.toggleTrack(.escapement), "免费版点击 Pro 轨 Escapement 必须被拒绝")
        XCTAssertFalse(engine.isTrackActive(.escapement))
        XCTAssertFalse(engine.isTrackActive(.brown))
        XCTAssertTrue(engine.isTrackActive(.rain))
    }

    func testFlowDriftRequiresProAndPersists() {
        resetAmbientState()
        defer {
            AmbientSoundEngine.shared.setFlowDriftEnabled(false)
            resetAmbientState()
        }
        let engine = AmbientSoundEngine.shared
        engine.setProUnlocked(false)
        engine.setFlowDriftEnabled(true)
        XCTAssertFalse(engine.flowDriftEnabled, "免费版不能开启 Flow Drift")

        engine.setProUnlocked(true)
        engine.setFlowDriftEnabled(true)
        XCTAssertTrue(engine.flowDriftEnabled)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: AmbientSoundEngine.DefaultsKey.flowDrift))

        engine.updateFlowDrift(focusElapsedSeconds: 3_600)
        engine.setFlowDriftEnabled(false)
        XCTAssertFalse(engine.flowDriftEnabled)
        XCTAssertFalse(UserDefaults.standard.bool(forKey: AmbientSoundEngine.DefaultsKey.flowDrift))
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
        engine.scheduleDeadline(deadline)
        XCTAssertEqual(engine.deadlineTaskGeneration, generation)
        XCTAssertEqual(engine.currentFadeLevel, 0.42, accuracy: 0.0001)

        let later = deadline.addingTimeInterval(60)
        engine.scheduleDeadline(later)
        XCTAssertNotEqual(engine.deadlineTaskGeneration, generation)
        XCTAssertEqual(engine.currentFadeLevel, 1, accuracy: 0.0001)
        XCTAssertEqual(engine.scheduledDeadline, later)

        engine.scheduleDeadline(nil)
        XCTAssertNil(engine.scheduledDeadline)
    }
}
