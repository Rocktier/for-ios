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
        }
    }

    var artName: String {
        switch self {
        case .rain: return "dl-scene-rain"
        case .brown, .wind: return "dl-scene-idle"
        case .fireplace, .pulse: return "dl-scene-pulse"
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

/// 计时页 / Deep Mode 的音景控制面板。
/// - 完整模式（计时页）：场景缩略图 + 能量驱动波形 + 播放键 + 5 轨开关 + 已开轨独立音量
///   + 双耳节拍 + 4 个场景预设 + 免费/Pro 说明。
/// - 紧凑模式（Deep Mode）：只留场景头、波形、播放键与 5 轨开关，消除「Deep Mode 关不掉声音」死角。
/// 免费只开放 Rain + Brown；Pro 解锁其余 3 轨、3 轨混音与全部预设。
struct AmbientSoundControl: View {
    let ambient: AmbientSoundEngine
    let theme: Theme
    var compact: Bool = false

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    private var dominantTrack: SoundTrack? {
        ambient.activeTracks.max { ambient.volume(for: $0) < ambient.volume(for: $1) }
    }

    private var displayArt: String {
        if let preset = ambient.activePreset { return preset.artName }
        if ambient.isPlaying, let dominantTrack { return dominantTrack.artName }
        return "dl-scene-idle"
    }

    private var displayTitle: LocalizedStringKey {
        if let preset = ambient.activePreset { return preset.titleKey }
        if ambient.isPlaying {
            let active = ambient.activeTracks
            if active.count == 1, let only = active.first { return only.titleKey }
            if active.isEmpty { return "Rain on a window" }
            return "Custom mix"
        }
        return "Desk at dusk"
    }

    var body: some View {
        VStack(spacing: compact ? 4 : 8) {
            headerRow
            trackChips
            if !compact {
                if !ambient.activeTracks.isEmpty {
                    trackSliders
                }
                if ambient.isTrackActive(.pulse) {
                    binauralRow
                }
                presetsRow
                if !unlocked {
                    Text("Up to 3 tracks at once. Free: Rain + Brown. Pro unlocks every track, scene, and the binaural beat.")
                        .font(.caption2)
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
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
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if let art = DeeplogArt.image(displayArt) {
                    art
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .saturation(0.78)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(theme.accent.opacity(0.28), lineWidth: 1)
                        )
                        .accessibilityHidden(true)
                }
                Text(displayTitle)
                    .font(.caption2)
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: 76, alignment: .leading)
            }
            .frame(width: 76, alignment: .leading)

            ZStack {
                SpectrumWaveform(
                    accent: theme.accent,
                    isPlaying: ambient.isPlaying,
                    animating: animatesSpectrum,
                    energy: ambient.mixEnergy
                )
                .frame(height: compact ? 36 : 44)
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
                        .shadow(
                            color: theme.accent.opacity(ambient.isPlaying && !reduceMotion ? 0.18 : 0),
                            radius: ambient.isPlaying && !reduceMotion ? 6 : 0
                        )
                        // 视觉直径 34pt，命中区补到 44pt。
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Ambient sound"))
                .accessibilityIdentifier("sound-toggle")
            }
            .frame(height: compact ? 40 : 46)
            .frame(maxWidth: .infinity)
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
        return Button {
            if locked {
                app.paywallContext = .soundscape
                return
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(active ? theme.accentText : (locked ? secondaryText : foreground.opacity(0.72)))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(active ? theme.accent.opacity(0.16) : foreground.opacity(0.05))
            )
            .overlay(
                Capsule().stroke(active ? theme.accent.opacity(0.45) : .clear, lineWidth: 1)
            )
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(track.titleKey))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("sound-track-\(track.rawValue)")
    }

    private var trackSliders: some View {
        VStack(spacing: 2) {
            ForEach(ambient.activeTracks) { track in
                HStack(spacing: 8) {
                    Text(track.titleKey)
                        .font(.caption2)
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 68, alignment: .leading)
                    Image(systemName: "speaker.wave.1")
                        .font(.caption2)
                        .foregroundStyle(secondaryText)
                    Slider(
                        value: Binding(
                            get: { ambient.volume(for: track) },
                            set: { ambient.setTrackVolume($0, for: track) }
                        ),
                        in: 0...1
                    )
                    .tint(theme.accent)
                    .accessibilityLabel(Text(track.titleKey))
                    .accessibilityIdentifier("sound-volume-\(track.rawValue)")
                }
                .frame(minHeight: 32)
            }
        }
    }

    private var binauralRow: some View {
        HStack(spacing: 8) {
            Button {
                ambient.toggleBinaural()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: ambient.binauralEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.caption2)
                    Text("10 Hz binaural beat")
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .foregroundStyle(ambient.binauralEnabled ? accentTextOnSurface : secondaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(ambient.binauralEnabled ? theme.accent.opacity(0.14) : foreground.opacity(0.05))
                )
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .accessibilityLabel(Text("10 Hz binaural beat"))
            .accessibilityAddTraits(ambient.binauralEnabled ? .isSelected : [])
            .accessibilityIdentifier("sound-binaural")

            Text("Headphones only")
                .font(.caption2)
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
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
        return Button {
            if locked {
                app.paywallContext = .soundscape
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
                            .fill(Color.black.opacity(0.35))
                            .frame(width: 36, height: 36)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: 72)
            }
            .frame(minHeight: 58)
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

    private static let lineWidth: CGFloat = 1.5
    private static let spacing: CGFloat = 2
    private static let breathPeriod: Double = 6.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !animating)) { timeline in
            Canvas { context, size in
                let time = animating ? timeline.date.timeIntervalSinceReferenceDate : 0
                drawSpectrum(in: &context, size: size, time: time)
            }
        }
    }

    private func drawSpectrum(in context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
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
