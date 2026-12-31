import Foundation

/// 六条可实时流式合成的立体声音轨标识（纯核心层，零 AVFoundation 依赖）。
public enum SoundTrackKind: String, CaseIterable, Sendable {
    case rain
    case brown
    case wind
    case fireplace
    case pulse
    case escapement
}

/// Circadian / Flow Drift（心流微演化）时间包络：前 30 分钟保持原样，
/// 之后用 30 分钟线性加深到 1.0，之后维持 1.0 不再变化。
public enum FlowDriftEnvelope {
    public static let warmupSeconds: TimeInterval = 30 * 60
    public static let rampSeconds: TimeInterval = 30 * 60

    public static func depth(afterFocusSeconds seconds: TimeInterval) -> Double {
        guard seconds.isFinite else { return 0 }
        if seconds <= warmupSeconds { return 0 }
        if seconds >= warmupSeconds + rampSeconds { return 1 }
        return min(1, max(0, (seconds - warmupSeconds) / rampSeconds))
    }
}

/// 单枚雨滴/火星瞬态发声器（定长纯值类型，零堆分配）。
public struct TransientVoice: Sendable {
    public var active: Bool = false
    public var phase: Double = 0
    public var frequency: Double = 1000
    public var amplitude: Double = 0
    public var decayPerSample: Double = 0.999
    public var noiseMix: Double = 0

    public init() {}

    @inline(__always)
    public mutating func trigger(
        frequency: Double,
        amplitude: Double,
        decayRate: Double,
        sampleRate: Double,
        noiseMix: Double = 0
    ) {
        self.active = true
        self.phase = 0
        self.frequency = frequency
        self.amplitude = amplitude
        self.decayPerSample = exp(-decayRate / max(1, sampleRate))
        self.noiseMix = noiseMix
    }

    @inline(__always)
    public mutating func nextSample(sampleRate: Double, whiteNoise: Double) -> Double {
        guard active else { return 0 }
        let tone = sin(phase)
        phase += 2.0 * Double.pi * frequency / sampleRate
        if phase > 2.0 * Double.pi {
            phase -= 2.0 * Double.pi
        }
        let mixed = tone * (1.0 - noiseMix) + whiteNoise * noiseMix
        let out = mixed * amplitude
        amplitude *= decayPerSample
        if amplitude < 0.0002 {
            active = false
            amplitude = 0
        }
        return out
    }
}

/// 单声道 Paul Kellet 粉红噪声滤波器状态（纯值类型）。
public struct PinkFilterState: Sendable {
    public var b0: Double = 0
    public var b1: Double = 0
    public var b2: Double = 0
    public var b3: Double = 0
    public var b4: Double = 0
    public var b5: Double = 0
    public var b6: Double = 0
    public var lowpass: Double = 0

    public init() {}

    @inline(__always)
    public mutating func process(_ white: Double) -> Double {
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
        b6 = white * 0.115926
        lowpass += 0.22 * (pink - lowpass)
        return lowpass
    }
}

/// 实时音频线程专用的无锁确定性伪随机生成器（xorshift64*，零锁零分配）。
public struct AudioRNG: Sendable {
    public var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    @inline(__always)
    public mutating func nextUInt64() -> UInt64 {
        var x = state
        x ^= x >> 12
        x ^= x << 25
        x ^= x >> 27
        state = x
        return x &* 2_685_821_657_736_338_717
    }

    @inline(__always)
    public mutating func nextUnit() -> Double {
        Double(nextUInt64() >> 11) * (1.0 / Double(1 << 53))
    }

    @inline(__always)
    public mutating func nextSigned() -> Double {
        nextUnit() * 2.0 - 1.0
    }
}

/// 单轨完整立体声 DSP 状态（纯值类型，可直接放入 UnsafeMutablePointer 供 CoreAudio 渲染回调零分配调用）。
public struct TrackDSPState: Sendable {
    public var kind: SoundTrackKind
    public var sampleRate: Double
    public var rngL: AudioRNG
    public var rngR: AudioRNG

    // Rain / Pink
    public var pinkL = PinkFilterState()
    public var pinkR = PinkFilterState()
    public var dropL0 = TransientVoice()
    public var dropL1 = TransientVoice()
    public var dropL2 = TransientVoice()
    public var dropR0 = TransientVoice()
    public var dropR1 = TransientVoice()
    public var dropR2 = TransientVoice()
    public var dropCursorL: Int = 0
    public var dropCursorR: Int = 0

    // Brown
    public var brownIntL: Double = 0
    public var brownStageL: Double = 0
    public var brownIntR: Double = 0
    public var brownStageR: Double = 0

    // Wind SVF
    public var windLowL: Double = 0
    public var windBandL: Double = 0
    public var windLowR: Double = 0
    public var windBandR: Double = 0

    // Fireplace
    public var fireBedL: Double = 0
    public var fireBedR: Double = 0
    public var crackleL0 = TransientVoice()
    public var crackleL1 = TransientVoice()
    public var crackleR0 = TransientVoice()
    public var crackleR1 = TransientVoice()

    // Pulse
    public var pulsePhaseL: Double = 0
    public var pulsePhaseR: Double = 0
    public var pulseBeatTime: Double = 0
    public var pulseShimmerPhase: Double = 0
    public var binauralEnabled: Bool = false

    // Escapement（天文台擒纵摆轮：4Hz / 28,800 vph 精密机械滴答 + 三谐波金属谐振阻尼）
    public var escapementSampleCount: Double = 0
    public var escapementNextTickSamples: Double = 0
    public var escapementTickIndex: UInt64 = 0
    public var escMode0L: Double = 0
    public var escMode0VelL: Double = 0
    public var escMode1L: Double = 0
    public var escMode1VelL: Double = 0
    public var escMode0R: Double = 0
    public var escMode0VelR: Double = 0
    public var escMode1R: Double = 0
    public var escMode1VelR: Double = 0
    public var escVoiceL = TransientVoice()
    public var escVoiceR = TransientVoice()
    public var escHighL = TransientVoice()
    public var escHighR = TransientVoice()
    public var escAirL: Double = 0
    public var escAirR: Double = 0

    // 慢漂移相位（L/R 错开，防止立体声塌缩或固定周期感）
    public var lfoPhaseL: Double = 0
    public var lfoPhaseR: Double = 1.9

    // Flow Drift（心流微演化）：开启后按专注时长缓慢微收高频、加深低频包裹感
    public var flowDriftEnabled: Bool = false
    public var flowDriftDepth: Double = 0
    public var flowDriftWarmL: Double = 0
    public var flowDriftWarmR: Double = 0
    public var flowDriftSubL: Double = 0
    public var flowDriftSubR: Double = 0
    /// 预计算的一阶低通系数：只在深度/采样率变化时更新，渲染内循环零 exp()。
    public var flowDriftWarmAlpha: Double = 0
    public var flowDriftSubAlpha: Double = 0

    public init(
        kind: SoundTrackKind,
        sampleRate: Double = 44_100,
        binauralEnabled: Bool = false,
        flowDriftEnabled: Bool = false,
        flowDriftDepth: Double = 0
    ) {
        self.kind = kind
        self.sampleRate = max(8_000, sampleRate)
        self.binauralEnabled = binauralEnabled
        self.flowDriftEnabled = flowDriftEnabled
        self.flowDriftDepth = min(1, max(0, flowDriftDepth.isFinite ? flowDriftDepth : 0))
        let baseSeed: UInt64
        switch kind {
        case .rain:       baseSeed = 0x5EED_1A11_2026_0001
        case .brown:      baseSeed = 0xB0B0_0001_2026_0002
        case .wind:       baseSeed = 0x5749_4E44_2026_0003
        case .fireplace:  baseSeed = 0xF1AE_0001_2026_0004
        case .pulse:      baseSeed = 0x9015_E001_2026_0005
        case .escapement: baseSeed = 0xE5CA_9E01_2026_0006
        }
        self.rngL = AudioRNG(seed: baseSeed)
        self.rngR = AudioRNG(seed: baseSeed ^ 0xA5A5_5A5A_F0F0_0F0F)
        // 首次触发稍作偏移，避免所有轨在 t = 0 同步打响
        self.escapementNextTickSamples = self.sampleRate * 0.04
        updateFlowDriftCoefficients()
    }

    /// 渲染单个立体声采样帧（严格限幅在 [-1.0, 1.0]，零堆分配，零锁）。
    @inline(__always)
    public mutating func nextStereoFrame() -> (left: Float, right: Float) {
        let out: (Double, Double)
        switch kind {
        case .rain:       out = renderRain()
        case .brown:      out = renderBrown()
        case .wind:       out = renderWind()
        case .fireplace:  out = renderFireplace()
        case .pulse:      out = renderPulse()
        case .escapement: out = renderEscapement()
        }
        var left = out.0
        var right = out.1
        if flowDriftEnabled && flowDriftDepth > 0 {
            (left, right) = applyFlowDrift(left, right, depth: flowDriftDepth)
        }
        let clampedL = Self.softLimit(left)
        let clampedR = Self.softLimit(right)
        return (Float(clampedL), Float(clampedR))
    }

    /// 按专注时长更新 Flow Drift 深度（关闭时强制为 0；零分配，可在音频回调外随时调用）。
    public mutating func updateFlowDrift(focusElapsedSeconds: TimeInterval) {
        let depth = flowDriftEnabled
            ? FlowDriftEnvelope.depth(afterFocusSeconds: focusElapsedSeconds)
            : 0
        setFlowDrift(enabled: flowDriftEnabled, depth: depth)
    }

    /// 设置 Flow Drift 开关与深度；系数在此预计算，渲染循环内不再调用 exp()。
    public mutating func setFlowDrift(enabled: Bool, depth: Double) {
        flowDriftEnabled = enabled
        flowDriftDepth = enabled ? min(1, max(0, depth.isFinite ? depth : 0)) : 0
        updateFlowDriftCoefficients()
    }

    private mutating func updateFlowDriftCoefficients() {
        let d = min(1.0, max(0.0, flowDriftDepth.isFinite ? flowDriftDepth : 0))
        let nyquistGuard = sampleRate * 0.42
        let warmCutoff = min(nyquistGuard, 14_000.0 - 6_000.0 * d)
        flowDriftWarmAlpha = 1.0 - exp(-2.0 * Double.pi * warmCutoff / sampleRate)
        let subCutoff = min(nyquistGuard, 110.0)
        flowDriftSubAlpha = 1.0 - exp(-2.0 * Double.pi * subCutoff / sampleRate)
    }

    /// Flow Drift 后级：一阶低通收暖高频（14kHz → 8kHz 随 depth 线性下移）+ 110Hz 以下低频包裹混入。
    /// 纯标量运算、无分配、无锁、无 exp()；输出仍由 `softLimit` 兜底限幅。
    @inline(__always)
    private mutating func applyFlowDrift(_ left: Double, _ right: Double, depth: Double) -> (Double, Double) {
        let d = min(1.0, max(0.0, depth))
        let warmAlpha = flowDriftWarmAlpha
        flowDriftWarmL += warmAlpha * (left - flowDriftWarmL)
        flowDriftWarmR += warmAlpha * (right - flowDriftWarmR)
        var outL = flowDriftWarmL
        var outR = flowDriftWarmR

        let subAlpha = flowDriftSubAlpha
        let mono = 0.5 * (outL + outR)
        flowDriftSubL += subAlpha * (mono - flowDriftSubL)
        flowDriftSubR += subAlpha * (mono - flowDriftSubR)
        let subGain = 0.5 * d
        outL += flowDriftSubL * subGain
        outR += flowDriftSubR * subGain
        return (outL, outR)
    }

    /// 软限幅：温和 tanh 压缩，保证输出永远有限且 |sample| <= 1.0。
    @inline(__always)
    private static func softLimit(_ x: Double) -> Double {
        guard x.isFinite else { return 0 }
        if abs(x) <= 0.72 { return x }
        return tanh(x)
    }

    // MARK: - Rain（独立双声道粉红噪声 + 泊松随机雨滴 + 慢漂移声场）

    @inline(__always)
    private mutating func renderRain() -> (Double, Double) {
        let wL = rngL.nextSigned()
        let wR = rngR.nextSigned()
        let bedL = pinkL.process(wL)
        let bedR = pinkR.process(wR)

        // 独立慢起伏，避免 4 秒循环听感
        lfoPhaseL += 2.0 * Double.pi * 0.11 / sampleRate
        lfoPhaseR += 2.0 * Double.pi * 0.083 / sampleRate
        if lfoPhaseL > 2.0 * Double.pi { lfoPhaseL -= 2.0 * Double.pi }
        if lfoPhaseR > 2.0 * Double.pi { lfoPhaseR -= 2.0 * Double.pi }

        let swellL = 1.0 + 0.13 * sin(lfoPhaseL)
        let swellR = 1.0 + 0.13 * sin(lfoPhaseR)

        // 泊松随机雨滴：每声道平均 ~4.5 滴/秒
        let dropProb = 4.5 / sampleRate
        if rngL.nextUnit() < dropProb {
            let freq = 950.0 + rngL.nextUnit() * 1450.0
            let amp = 0.05 + rngL.nextUnit() * 0.08
            let decay = 52.0 + rngL.nextUnit() * 38.0
            switch dropCursorL % 3 {
            case 0: dropL0.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            case 1: dropL1.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            default: dropL2.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            }
            dropCursorL &+= 1
        }
        if rngR.nextUnit() < dropProb {
            let freq = 900.0 + rngR.nextUnit() * 1500.0
            let amp = 0.05 + rngR.nextUnit() * 0.08
            let decay = 52.0 + rngR.nextUnit() * 38.0
            switch dropCursorR % 3 {
            case 0: dropR0.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            case 1: dropR1.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            default: dropR2.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate)
            }
            dropCursorR &+= 1
        }

        let dropsL = dropL0.nextSample(sampleRate: sampleRate, whiteNoise: wL)
            + dropL1.nextSample(sampleRate: sampleRate, whiteNoise: wL)
            + dropL2.nextSample(sampleRate: sampleRate, whiteNoise: wL)
        let dropsR = dropR0.nextSample(sampleRate: sampleRate, whiteNoise: wR)
            + dropR1.nextSample(sampleRate: sampleRate, whiteNoise: wR)
            + dropR2.nextSample(sampleRate: sampleRate, whiteNoise: wR)

        // 轻微自然声场串音（12%），既保留宽广立体声又自然融合
        let rawL = bedL * 1.45 * swellL + dropsL
        let rawR = bedR * 1.45 * swellR + dropsR
        return ((rawL + 0.12 * rawR) * 0.42, (rawR + 0.12 * rawL) * 0.42)
    }

    // MARK: - Brown（独立双声道二阶积分低通褐噪声 + 慢呼吸）

    @inline(__always)
    private mutating func renderBrown() -> (Double, Double) {
        let wL = rngL.nextSigned()
        let wR = rngR.nextSigned()
        brownIntL = (brownIntL + 0.02 * wL) * 0.996
        brownStageL += 0.12 * (brownIntL - brownStageL)
        brownIntR = (brownIntR + 0.02 * wR) * 0.996
        brownStageR += 0.12 * (brownIntR - brownStageR)

        lfoPhaseL += 2.0 * Double.pi * 0.07 / sampleRate
        lfoPhaseR += 2.0 * Double.pi * 0.057 / sampleRate
        if lfoPhaseL > 2.0 * Double.pi { lfoPhaseL -= 2.0 * Double.pi }
        if lfoPhaseR > 2.0 * Double.pi { lfoPhaseR -= 2.0 * Double.pi }

        let swellL = 1.0 + 0.08 * sin(lfoPhaseL)
        let swellR = 1.0 + 0.08 * sin(lfoPhaseR)
        let rawL = brownStageL * 2.1 * swellL
        let rawR = brownStageR * 2.1 * swellR
        return ((rawL + 0.15 * rawR) * 0.48, (rawR + 0.15 * rawL) * 0.48)
    }

    // MARK: - Wind（双声道状态变量带通滤波 + 错相慢漂移呼吸）

    @inline(__always)
    private mutating func renderWind() -> (Double, Double) {
        lfoPhaseL += 2.0 * Double.pi * 0.13 / sampleRate
        lfoPhaseR += 2.0 * Double.pi * 0.097 / sampleRate
        if lfoPhaseL > 2.0 * Double.pi { lfoPhaseL -= 2.0 * Double.pi }
        if lfoPhaseR > 2.0 * Double.pi { lfoPhaseR -= 2.0 * Double.pi }

        let lfoL = 0.5 + 0.5 * sin(lfoPhaseL)
        let lfoR = 0.5 + 0.5 * sin(lfoPhaseR)
        let cutoffL = 230.0 + 360.0 * lfoL
        let cutoffR = 250.0 + 340.0 * lfoR
        let fL = 2.0 * sin(Double.pi * cutoffL / sampleRate)
        let fR = 2.0 * sin(Double.pi * cutoffR / sampleRate)
        let q = 0.36

        let wL = rngL.nextSigned()
        let highL = wL - windLowL - q * windBandL
        windBandL += fL * highL
        windLowL += fL * windBandL

        let wR = rngR.nextSigned()
        let highR = wR - windLowR - q * windBandR
        windBandR += fR * highR
        windLowR += fR * windBandR

        let breathL = 0.34 + 0.66 * lfoL
        let breathR = 0.34 + 0.66 * lfoR
        return (windBandL * breathL * 0.34, windBandR * breathR * 0.34)
    }

    // MARK: - Fireplace（立体声温暖火膛底噪 + 泊松随机木柴噼啪瞬态）

    @inline(__always)
    private mutating func renderFireplace() -> (Double, Double) {
        let wL = rngL.nextSigned()
        let wR = rngR.nextSigned()
        fireBedL += 0.028 * (wL - fireBedL)
        fireBedR += 0.028 * (wR - fireBedR)

        lfoPhaseL += 2.0 * Double.pi * 0.19 / sampleRate
        lfoPhaseR += 2.0 * Double.pi * 0.14 / sampleRate
        if lfoPhaseL > 2.0 * Double.pi { lfoPhaseL -= 2.0 * Double.pi }
        if lfoPhaseR > 2.0 * Double.pi { lfoPhaseR -= 2.0 * Double.pi }

        // 泊松随机噼啪声（左右独立，平均每声道 ~3.8 次/秒）
        let crackleProb = 3.8 / sampleRate
        if rngL.nextUnit() < crackleProb {
            let freq = 1800.0 + rngL.nextUnit() * 1900.0
            let amp = 0.09 + rngL.nextUnit() * 0.22
            let decay = 38.0 + rngL.nextUnit() * 58.0
            let noiseMix = rngL.nextUnit() > 0.45 ? 0.85 : 0.25
            if !crackleL0.active {
                crackleL0.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate, noiseMix: noiseMix)
            } else {
                crackleL1.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate, noiseMix: noiseMix)
            }
        }
        if rngR.nextUnit() < crackleProb {
            let freq = 1700.0 + rngR.nextUnit() * 2000.0
            let amp = 0.09 + rngR.nextUnit() * 0.22
            let decay = 38.0 + rngR.nextUnit() * 58.0
            let noiseMix = rngR.nextUnit() > 0.45 ? 0.85 : 0.25
            if !crackleR0.active {
                crackleR0.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate, noiseMix: noiseMix)
            } else {
                crackleR1.trigger(frequency: freq, amplitude: amp, decayRate: decay, sampleRate: sampleRate, noiseMix: noiseMix)
            }
        }

        let popL = crackleL0.nextSample(sampleRate: sampleRate, whiteNoise: wL)
            + crackleL1.nextSample(sampleRate: sampleRate, whiteNoise: wL)
        let popR = crackleR0.nextSample(sampleRate: sampleRate, whiteNoise: wR)
            + crackleR1.nextSample(sampleRate: sampleRate, whiteNoise: wR)

        let flickerL = 0.88 + 0.12 * sin(lfoPhaseL)
        let flickerR = 0.88 + 0.12 * sin(lfoPhaseR)
        let outL = fireBedL * 1.45 * flickerL + popL * 0.72 + popR * 0.15
        let outR = fireBedR * 1.45 * flickerR + popR * 0.72 + popL * 0.15
        return (outL * 0.46, outR * 0.46)
    }

    // MARK: - Soft Pulse（60 BPM 柔和节拍脉冲，可选 10 Hz 双耳节拍 + 温和立体声声场）

    @inline(__always)
    private mutating func renderPulse() -> (Double, Double) {
        let beatLength = 1.0 // 60 BPM
        let attack = 0.02
        let envelope: Double
        if pulseBeatTime < attack {
            envelope = pulseBeatTime / attack
        } else {
            envelope = exp(-(pulseBeatTime - attack) * 10.5)
        }
        pulseBeatTime += 1.0 / sampleRate
        if pulseBeatTime >= beatLength {
            pulseBeatTime -= beatLength
        }

        let leftHz = 100.0
        let rightHz = binauralEnabled ? 110.0 : 100.0
        let leftTone = sin(pulsePhaseL)
        // 非双耳模式给右声道一个 42° 的自然立体声相位宽展 + 微弱独立暖底噪，
        // 避免简单复制单声道导致头中效应，同时保留完全同频柔和节拍。
        let rightTone = binauralEnabled ? sin(pulsePhaseR) : sin(pulsePhaseR + 0.73)

        pulsePhaseL += 2.0 * Double.pi * leftHz / sampleRate
        pulsePhaseR += 2.0 * Double.pi * rightHz / sampleRate
        if pulsePhaseL > 2.0 * Double.pi { pulsePhaseL -= 2.0 * Double.pi }
        if pulsePhaseR > 2.0 * Double.pi { pulsePhaseR -= 2.0 * Double.pi }

        // 极轻的微呼吸空气底，防止 20 秒完全周期重复
        let wL = rngL.nextSigned()
        let wR = rngR.nextSigned()
        escAirL += 0.04 * (wL - escAirL)
        escAirR += 0.04 * (wR - escAirR)

        let amp = 0.24
        let outL = leftTone * envelope * amp + escAirL * 0.025
        let outR = rightTone * envelope * amp + escAirR * 0.025
        return (outL, outR)
    }

    // MARK: - Escapement（第 6 轨 Pro 品牌专属：天文台擒纵摆轮 4Hz 精密机械滴答 + 金属谐振阻尼）

    @inline(__always)
    private mutating func renderEscapement() -> (Double, Double) {
        let wL = rngL.nextSigned()
        let wR = rngR.nextSigned()
        // 极低音量表壳共鸣空气底噪（独立 L/R）
        escAirL += 0.06 * (wL - escAirL)
        escAirR += 0.06 * (wR - escAirR)

        escapementSampleCount += 1.0
        if escapementSampleCount >= escapementNextTickSamples {
            let isTick = (escapementTickIndex & 1) == 0
            // 4Hz（28,800 vph 瑞士天文台高频摆轮），每步叠加 ±0.35% 机械微抖动与自然声像交替
            let jitter = 1.0 + rngL.nextSigned() * 0.0035
            escapementNextTickSamples += (sampleRate / 4.0) * jitter
            escapementTickIndex &+= 1

            let vel = 0.88 + rngR.nextUnit() * 0.16
            let baseFreq = isTick ? 1920.0 : 1580.0
            let highFreq = isTick ? 4420.0 : 3790.0
            // 交替微声像：tick 偏左 68/32，tock 偏右 32/68，宛如表机芯摆轮在眼前左右往复
            let panL = isTick ? 0.68 : 0.30
            let panR = isTick ? 0.30 : 0.68

            escVoiceL.trigger(
                frequency: baseFreq + rngL.nextSigned() * 14.0,
                amplitude: 0.26 * vel * panL,
                decayRate: 135.0,
                sampleRate: sampleRate,
                noiseMix: 0.18
            )
            escVoiceR.trigger(
                frequency: baseFreq + rngR.nextSigned() * 18.0,
                amplitude: 0.26 * vel * panR,
                decayRate: 135.0,
                sampleRate: sampleRate,
                noiseMix: 0.18
            )
            // 柔和金属游丝泛音阻尼（更慢衰减）
            escHighL.trigger(
                frequency: highFreq,
                amplitude: 0.11 * vel * panL,
                decayRate: 78.0,
                sampleRate: sampleRate,
                noiseMix: 0.08
            )
            escHighR.trigger(
                frequency: highFreq * 1.012,
                amplitude: 0.11 * vel * panR,
                decayRate: 78.0,
                sampleRate: sampleRate,
                noiseMix: 0.08
            )
        }

        let tickL = escVoiceL.nextSample(sampleRate: sampleRate, whiteNoise: wL)
            + escHighL.nextSample(sampleRate: sampleRate, whiteNoise: wL)
        let tickR = escVoiceR.nextSample(sampleRate: sampleRate, whiteNoise: wR)
            + escHighR.nextSample(sampleRate: sampleRate, whiteNoise: wR)

        let outL = tickL + escAirL * 0.05
        let outR = tickR + escAirR * 0.05
        return (outL, outR)
    }
}

/// 离线批量渲染与问表提示音（Minute Repeater）及单测工具。
public enum SoundscapeDSP {
    /// 离线渲染指定音轨的立体声采样（用于单测验证无 NaN、无削波、真立体声相关度与非周期性）。
    /// `flowDrift` 开启时按 `focusElapsedSeconds` 用 `FlowDriftEnvelope` 算出当前演化深度。
    public static func renderTrack(
        _ kind: SoundTrackKind,
        seconds: Double,
        sampleRate: Double = 44_100,
        binaural: Bool = false,
        flowDrift: Bool = false,
        focusElapsedSeconds: TimeInterval = 0
    ) -> (left: [Float], right: [Float]) {
        let count = max(1, Int((seconds * sampleRate).rounded()))
        var state = TrackDSPState(
            kind: kind,
            sampleRate: sampleRate,
            binauralEnabled: binaural,
            flowDriftEnabled: flowDrift,
            flowDriftDepth: flowDrift ? FlowDriftEnvelope.depth(afterFocusSeconds: focusElapsedSeconds) : 0
        )
        var left = [Float](repeating: 0, count: count)
        var right = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let frame = state.nextStereoFrame()
            left[i] = frame.left
            right[i] = frame.right
        }
        return (left, right)
    }

    /// 问表到点提示音（Minute Repeater）：三谐波指数衰减金属音簧，双轻叩（基频 + 2.76× + 5.4× 泛音）。
    /// 返回立体声双声道（右耳带 2.4ms 自然箱体延迟与微弱阻尼差异，确保柔和空间感）。
    public static func renderMinuteRepeater(
        sampleRate: Double = 44_100,
        duration: Double = 1.15
    ) -> (left: [Float], right: [Float]) {
        let count = max(1, Int((duration * sampleRate).rounded()))
        var left = [Float](repeating: 0, count: count)
        var right = [Float](repeating: 0, count: count)

        let strikes: [(start: Double, baseHz: Double, gain: Double)] = [
            (0.0, 528.0, 0.34),
            (0.36, 660.0, 0.28),
        ]
        let attack = 0.004
        let rightDelaySeconds = 0.0024

        for i in 0..<count {
            let tL = Double(i) / sampleRate
            let tR = max(0, tL - rightDelaySeconds)
            var sumL = 0.0
            var sumR = 0.0
            for strike in strikes {
                if tL >= strike.start {
                    sumL += gongSample(dt: tL - strike.start, f0: strike.baseHz, attack: attack, warmth: 1.0) * strike.gain
                }
                if tR >= strike.start {
                    sumR += gongSample(dt: tR - strike.start, f0: strike.baseHz * 1.003, attack: attack, warmth: 0.92) * strike.gain
                }
            }
            // 尾端 25ms 柔和收口，确保零爆音
            let tail = min(1.0, max(0.0, (duration - tL) / 0.025))
            left[i] = Float(max(-1.0, min(1.0, sumL * tail)))
            right[i] = Float(max(-1.0, min(1.0, sumR * tail)))
        }
        return (left, right)
    }

    @inline(__always)
    private static func gongSample(dt: Double, f0: Double, attack: Double, warmth: Double) -> Double {
        let envAttack = dt < attack ? (dt / attack) : 1.0
        let h1 = sin(2.0 * Double.pi * f0 * dt) * exp(-dt * 4.4)
        let h2 = sin(2.0 * Double.pi * (f0 * 2.76) * dt) * exp(-dt * 9.2) * 0.42 * warmth
        let h3 = sin(2.0 * Double.pi * (f0 * 5.40) * dt) * exp(-dt * 17.5) * 0.18 * warmth
        return (h1 + h2 + h3) * envAttack
    }

    /// 计算左右声道皮尔逊相关系数（绝对值 < 0.95 证明真立体声非复制单声道）。
    public static func pearsonCorrelation(left: [Float], right: [Float]) -> Double {
        let n = min(left.count, right.count)
        guard n > 1 else { return 0 }
        var sumL = 0.0
        var sumR = 0.0
        for i in 0..<n {
            sumL += Double(left[i])
            sumR += Double(right[i])
        }
        let meanL = sumL / Double(n)
        let meanR = sumR / Double(n)
        var cov = 0.0
        var varL = 0.0
        var varR = 0.0
        for i in 0..<n {
            let dl = Double(left[i]) - meanL
            let dr = Double(right[i]) - meanR
            cov += dl * dr
            varL += dl * dl
            varR += dr * dr
        }
        let denom = sqrt(varL * varR)
        guard denom > 1e-12 else { return 0 }
        return cov / denom
    }
}
