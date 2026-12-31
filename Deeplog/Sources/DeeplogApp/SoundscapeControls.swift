import SwiftUI
import DeeplogUI

extension SoundTrack {
    var titleKey: LocalizedStringKey {
        switch self {
        case .rain: return "Rain"
        case .brown: return "Brown noise"
        case .wind: return "Wind"
        case .fireplace: return "Fireplace"
        case .pulse: return "Soft pulse"
        case .escapement: return "Escapement"
        }
    }

    var artName: String {
        switch self {
        case .rain: return "dl-scene-rain"
        case .brown, .wind: return "dl-scene-idle"
        case .fireplace, .pulse, .escapement: return "dl-scene-pulse"
        }
    }
}

extension SoundScenePreset {
    var titleKey: LocalizedStringKey {
        switch id {
        case "rain-window": return "Rain on a window"
        case "watch-escapement": return "Watch escapement"
        case "desk-dusk": return "Desk at dusk"
        case "quiet-room": return "Quiet room"
        default: return "Rain on a window"
        }
    }
}

/// 当前场景/声景的展示摘要：主计时页紧凑条、Deep Mode 紧凑面板与混音器共用。
@MainActor
private enum SoundscapeDisplay {
    static func artName(for ambient: AmbientSoundEngine) -> String {
        if let preset = ambient.activePreset { return preset.artName }
        if ambient.isPlaying,
           let dominant = ambient.activeTracks.max(by: { ambient.volume(for: $0) < ambient.volume(for: $1) }) {
            return dominant.artName
        }
        return "dl-scene-idle"
    }

    static func titleKey(for ambient: AmbientSoundEngine) -> LocalizedStringKey {
        if let preset = ambient.activePreset { return preset.titleKey }
        if ambient.isPlaying {
            let active = ambient.activeTracks
            if active.count == 1, let only = active.first { return only.titleKey }
            if active.isEmpty { return "Rain on a window" }
            return "Custom mix"
        }
        return "Desk at dusk"
    }
}

/// 主计时页的单行紧凑音景条（≤56pt）：播放键 + 波形 + 当前场景名 + Mix 入口。
/// 完整混音控制移进 `SoundscapeMixerSheet`，不再和计时环争高度。
struct CompactSoundscapeBar: View {
    let ambient: AmbientSoundEngine
    let theme: Theme
    let onMix: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 测得的整条可用宽度：窄屏（如 SE 2 375pt）收窄波形，把空间留给场景名。
    @State private var measuredWidth: CGFloat = 0

    private var animatesSpectrum: Bool {
        ambient.isPlaying && !reduceMotion && !AmbientMotion.isUITesting
    }

    private var waveformWidth: CGFloat {
        measuredWidth > 0 && measuredWidth < 360 ? 44 : 64
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                ambient.toggle()
            } label: {
                Image(systemName: ambient.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ambient.isPlaying ? theme.buttonText : theme.accentText)
                    .frame(width: 34, height: 34)
                    .background(
                        Circle().fill(ambient.isPlaying ? theme.accent : theme.foreground.opacity(0.06))
                    )
                    .overlay(
                        Circle().stroke(
                            theme.accent.opacity(ambient.isPlaying ? 0 : 0.45),
                            lineWidth: 1
                        )
                    )
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Ambient sound"))
            .accessibilityIdentifier("sound-toggle")

            SpectrumWaveform(
                accent: theme.accent,
                isPlaying: ambient.isPlaying,
                animating: animatesSpectrum,
                energy: ambient.mixEnergy,
                liveEnergyProvider: { ambient.liveAudioEnergy }
            )
            .frame(width: waveformWidth, height: 32)
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(SoundscapeDisplay.titleKey(for: ambient))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(theme.foreground.opacity(0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onMix) {
                Text("Mix")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentText)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(theme.accent.opacity(0.12)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Mix"))
            .accessibilityIdentifier("sound-mix-entry")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.foreground.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(theme.foreground.opacity(0.09), lineWidth: 1)
                )
        }
        .background(alignment: .leading) {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { measuredWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in measuredWidth = width }
            }
        }
    }
}

/// 独立混音器 sheet：承载完整音景控制（5 轨、逐轨音量、10 Hz 双耳节拍、4 个场景预设）。
/// 从主计时页 `Mix` 打开，至少 medium detent；与计时环高度彻底解耦。
struct SoundscapeMixerSheet: View {
    let ambient: AmbientSoundEngine
    let theme: Theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Soundscape mix")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(theme.foreground)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.foreground.opacity(0.7))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Done"))
                    .accessibilityIdentifier("sound-mix-close")
                }
                .padding(.top, 18)
                .padding(.horizontal, 20)

                AmbientSoundControl(ambient: ambient, theme: theme)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
            }
        }
        .background(theme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// 计时页混音器 / Deep Mode 的紧凑音景面板。
/// - 完整模式（Mix sheet）：场景头 + 能量驱动波形 + 播放键 + 5 轨开关 + 两行式独立音量
///   + 双耳节拍 + 4 个场景预设 + 免费/Pro 说明。
/// - 紧凑模式（Deep Mode）：场景头可点开音量滑块，消除「Deep Mode 关不掉声音 / 调不了音量」死角。
/// 免费只开放 Rain；Pro 解锁其余 5 轨、3 轨混音、Flow Drift、双耳节拍与全部预设。
/// 免费用户点锁轨/锁预设/Flow Drift 时先试听 15 秒 3 轨立体声预览，再弹买断墙。
struct AmbientSoundControl: View {
    let ambient: AmbientSoundEngine
    let theme: Theme
    var compact: Bool = false

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var compactExpanded = false

    private var unlocked: Bool { app.isUnlocked }

    /// 紧凑模式挂在 Deep Mode 深色背板上，不跟随浅色主题的墨色前景。
    private var foreground: Color {
        compact ? Color(red: 0.96, green: 0.96, blue: 0.96) : theme.foreground
    }

    private var secondaryText: Color {
        foreground.opacity(compact ? 0.66 : 0.58)
    }

    private var accentTextOnSurface: Color {
        compact ? theme.accent : theme.accentText
    }

    private var animatesSpectrum: Bool {
        ambient.isPlaying && !reduceMotion && !AmbientMotion.isUITesting
    }

    private var atMixLimit: Bool {
        ambient.activeTrackCount >= ambient.mixLimit
    }

    private func previewMix(including track: SoundTrack) -> [SoundTrack: Double] {
        switch track {
        case .fireplace:
            return [.rain: 0.32, .fireplace: 0.40, .escapement: 0.18]
        case .brown:
            return [.rain: 0.34, .brown: 0.40, .escapement: 0.16]
        default:
            return [.rain: 0.28, track: 0.44, .fireplace: 0.18]
        }
    }

    private func openSoundscapePaywall() {
        if compact {
            app.paywallContext = .soundscape
            return
        }
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            app.paywallContext = .soundscape
        }
    }

    var body: some View {
        VStack(spacing: compact ? 4 : 10) {
            headerRow
            trackChips
            if !compact || compactExpanded {
                if !ambient.activeTracks.isEmpty {
                    trackSliders
                }
            }
            if !compact {
                if ambient.isTrackActive(.pulse) {
                    binauralRow
                }
                flowDriftRow
                presetsRow
            }
            // 免费用户只开放 1 轨 Rain，其余锁轨点击走试听+付费墙，
            // 不会替换任何轨——「替换最早轨」提示只对 Pro 成立。
            if unlocked && atMixLimit {
                Text("Mix full — tapping a track replaces the earliest one.")
                    .font(.caption2)
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !compact && !unlocked {
                Text("Up to 3 tracks at once. Free: Rain only. Pro unlocks every track, scene, Flow Drift, and the binaural beat.")
                    .font(.caption2)
                    .foregroundStyle(secondaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 6 : 8)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(foreground.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(foreground.opacity(0.09), lineWidth: 1)
                )
        }
    }

    private var headerRow: some View {
        HStack(spacing: compact ? 8 : 12) {
            if let art = DeeplogArt.image(SoundscapeDisplay.artName(for: ambient)) {
                art
                    .resizable()
                    .scaledToFill()
                    .frame(width: compact ? 34 : 44, height: compact ? 34 : 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .saturation(0.78)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(theme.accent.opacity(0.28), lineWidth: 1)
                    )
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                if compact {
                    Button {
                        compactExpanded.toggle()
                    } label: {
                        HStack(spacing: 4) {
                            Text(SoundscapeDisplay.titleKey(for: ambient))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(foreground)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                                .multilineTextAlignment(.leading)
                            Image(systemName: compactExpanded ? "chevron.up" : "slider.horizontal.3")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(accentTextOnSurface)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Ambient volume"))
                    .accessibilityIdentifier("sound-compact-volume-toggle")
                } else {
                    Text(SoundscapeDisplay.titleKey(for: ambient))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(foreground)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                SpectrumWaveform(
                    accent: theme.accent,
                    isPlaying: ambient.isPlaying,
                    animating: animatesSpectrum,
                    energy: ambient.mixEnergy,
                    liveEnergyProvider: { ambient.liveAudioEnergy }
                )
                .frame(width: compact ? 72 : 120, height: compact ? 36 : 46)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                Button {
                    ambient.toggle()
                } label: {
                    Image(systemName: ambient.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ambient.isPlaying ? theme.buttonText : accentTextOnSurface)
                        .frame(width: 34, height: 34)
                        .background(
                            Circle().fill(ambient.isPlaying ? theme.accent : (compact ? Color.white.opacity(0.08) : theme.background))
                        )
                        .overlay(
                            Circle().stroke(
                                theme.accent.opacity(ambient.isPlaying ? 0 : 0.45),
                                lineWidth: 1
                            )
                        )
                        // 视觉直径 34pt，命中区补到 44pt。
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Ambient sound"))
                .accessibilityIdentifier("sound-toggle")
            }
            .frame(height: compact ? 44 : 48)
        }
    }

    private var trackChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SoundTrack.allCases) { track in
                    trackChip(track)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func trackChip(_ track: SoundTrack) -> some View {
        let active = ambient.isTrackActive(track)
        let locked = track.isPro && !unlocked
        let dimmedAtLimit = !active && !locked && atMixLimit
        return Button {
            if locked {
                ambient.startPreview(mix: previewMix(including: track))
                openSoundscapePaywall()
                return
            }
            if dimmedAtLimit {
                Haptics.play(.selection)
            }
            _ = ambient.toggleTrack(track)
        } label: {
            HStack(spacing: 4) {
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .semibold))
                }
                Text(track.titleKey)
                    .font(.caption2.weight(.medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(active ? accentTextOnSurface : (locked ? secondaryText : foreground.opacity(0.72)))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(active ? theme.accent.opacity(0.16) : foreground.opacity(0.05))
            )
            .overlay(
                Capsule().stroke(active ? theme.accent.opacity(0.45) : .clear, lineWidth: 1)
            )
            .opacity(dimmedAtLimit ? 0.45 : 1)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(track.titleKey))
        .accessibilityHint(dimmedAtLimit ? Text("Mix full — tapping a track replaces the earliest one.") : Text(verbatim: ""))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("sound-track-\(track.rawValue)")
    }

    private var trackSliders: some View {
        VStack(spacing: compact ? 4 : 8) {
            ForEach(ambient.activeTracks) { track in
                trackVolumeRow(track)
            }
        }
    }

    private func trackVolumeRow(_ track: SoundTrack) -> some View {
        let percent = Int((ambient.volume(for: track) * 100).rounded())
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(track.titleKey)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(compact ? foreground : foreground.opacity(0.86))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text("\(percent)%")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(secondaryText)
            }
            Slider(
                value: Binding(
                    get: { ambient.volume(for: track) },
                    set: { ambient.setTrackVolume($0, for: track) }
                ),
                in: AmbientSoundEngine.minimumTrackVolume...1
            )
            .tint(theme.accent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityLabel(Text(track.titleKey))
            .accessibilityValue(Text("\(percent)%"))
            .accessibilityIdentifier("sound-volume-\(track.rawValue)")
        }
    }

    private var binauralRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                ambient.toggleBinaural()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: ambient.binauralEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.caption2)
                    Text("10 Hz binaural beat")
                        .font(.caption2.weight(.medium))
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(ambient.binauralEnabled ? accentTextOnSurface : secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(ambient.binauralEnabled ? theme.accent.opacity(0.14) : foreground.opacity(0.05))
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("10 Hz binaural beat"))
            .accessibilityAddTraits(ambient.binauralEnabled ? .isSelected : [])
            .accessibilityIdentifier("sound-binaural")

            Text("Headphones only")
                .font(.caption2)
                .foregroundStyle(secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 4)
        }
    }

    private var flowDriftRow: some View {
        let locked = !unlocked
        let on = unlocked && ambient.flowDriftEnabled
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                if locked {
                    ambient.startPreview()
                    openSoundscapePaywall()
                    return
                }
                ambient.toggleFlowDrift()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: locked ? "lock.fill" : (on ? "checkmark.circle.fill" : "circle"))
                        .font(.caption2)
                    Text("Flow Drift")
                        .font(.caption2.weight(.medium))
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.leading)
                }
                .foregroundStyle(on ? accentTextOnSurface : secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(on ? theme.accent.opacity(0.14) : foreground.opacity(0.05))
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Flow Drift"))
            .accessibilityAddTraits(on ? .isSelected : [])
            .accessibilityIdentifier("sound-flow-drift")

            Text("Warms and deepens the sound after 30 minutes of focus.")
                .font(.caption2)
                .foregroundStyle(secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 4)
        }
    }

    private var presetsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SoundScenePreset.all) { preset in
                    presetChip(preset)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func presetChip(_ preset: SoundScenePreset) -> some View {
        let selected = ambient.activePresetID == preset.id
        let locked = !unlocked
        let dimColor = Color(red: 0.08, green: 0.08, blue: 0.08)
        return Button {
            if locked {
                ambient.startPreview(mix: preset.mix)
                openSoundscapePaywall()
                return
            }
            ambient.selectPreset(preset)
            if !ambient.isPlaying {
                ambient.start()
            }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if let art = DeeplogArt.image(preset.artName) {
                        art
                            .resizable()
                            .scaledToFill()
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .saturation(0.78)
                    } else {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(foreground.opacity(0.08))
                            .frame(width: 36, height: 36)
                    }
                    if locked {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(dimColor.opacity(0.35))
                            .frame(width: 36, height: 36)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.96))
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            selected ? theme.accent : foreground.opacity(0.16),
                            lineWidth: selected ? 1.5 : 1
                        )
                )
                Text(preset.titleKey)
                    .font(.caption2)
                    .foregroundStyle(selected ? accentTextOnSurface : secondaryText)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 92)
            }
            .frame(width: 92)
            .frame(minHeight: 76)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(preset.titleKey))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("sound-preset-\(preset.id)")
    }
}

/// 对称密集细竖线频谱：1.5pt 线宽、2pt 间距，以中线镜像对称，左亮右暗。
/// 振幅由混音能量驱动；播放时以 6s 低频正弦轻呼吸（禁 spring 过冲）；
/// 暂停 / Reduce Motion 停在静态帧。
struct SpectrumWaveform: View {
    let accent: Color
    let isPlaying: Bool
    let animating: Bool
    var energy: Double = 0.6
    /// 实时音频回调 RMS 电平读取闭包（主线程无锁读取，Reduce Motion 时回落静态均衡柱）。
    var liveEnergyProvider: (() -> Double)? = nil

    private static let lineWidth: CGFloat = 1.5
    private static let spacing: CGFloat = 2
    private static let breathPeriod: Double = 6.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animating)) { timeline in
            Canvas { context, size in
                let time = animating ? timeline.date.timeIntervalSinceReferenceDate : 0
                let effectiveEnergy = (animating && isPlaying)
                    ? (liveEnergyProvider?() ?? energy)
                    : energy
                drawSpectrum(in: &context, size: size, time: time, energy: effectiveEnergy)
            }
        }
    }

    private func drawSpectrum(in context: inout GraphicsContext, size: CGSize, time: TimeInterval, energy: Double) {
        let pitch = Self.lineWidth + Self.spacing
        let count = max(1, Int((size.width + Self.spacing) / pitch))
        let totalWidth = CGFloat(count) * Self.lineWidth + CGFloat(count - 1) * Self.spacing
        let startX = (size.width - totalWidth) / 2 + Self.lineWidth / 2
        let midY = size.height / 2
        let maxHalf = max(2, size.height / 2 - 2)
        // 播放态舒展律动，暂停态优雅收束为平静水面基线（而非僵在半高）。
        let intensity: CGFloat = isPlaying ? 1 : 0.16
        let energyScale = CGFloat(0.35 + 0.65 * min(1, max(0, energy)))
        let phase = time * (2 * Double.pi / Self.breathPeriod)
        let playingFactor: Double = isPlaying ? 1 : 0

        for i in 0..<count {
            let u = count > 1 ? Double(i) / Double(count - 1) : 0.5
            // 以中线镜像：distance 0 = 中央、1 = 两端，振幅左右对称。
            let distance = abs(u - 0.5) * 2
            let envelope = 0.32 + 0.68 * sin(distance * .pi)
            let ripple = 0.55 + 0.45 * sin(distance * 9.5 + phase * playingFactor)
            let amplitude = min(1, max(0.12, envelope * ripple))
            let halfHeight = max(1.5, maxHalf * CGFloat(amplitude) * intensity * energyScale)
            let x = startX + CGFloat(i) * pitch
            // 左亮右暗：0.90 → 0.12；暂停时整体压暗。
            let brightness = 1 - u
            let opacity = (0.12 + 0.78 * brightness) * (isPlaying ? 1 : 0.45)
            var line = Path()
            line.move(to: CGPoint(x: x, y: midY - halfHeight))
            line.addLine(to: CGPoint(x: x, y: midY + halfHeight))
            context.stroke(
                line,
                with: .color(accent.opacity(opacity)),
                style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
            )
        }
    }
}
