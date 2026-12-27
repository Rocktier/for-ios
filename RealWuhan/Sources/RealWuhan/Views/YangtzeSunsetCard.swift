import SwiftUI
import Foundation

// MARK: - Offline snapshot

/// Everything the 江滩日落与江风呼吸 card needs for the current local day.
///
/// Built only from bundled seasonal data (`weather-guide.json`) plus a small
/// static sunset table for Wuhan's latitude. No network, no location, no
/// timers that change the marquee numbers: the card is safe to render offline.
struct YangtzeSunsetModel: Equatable {

    enum Stage: Equatable {
        case golden
        case blue

        var label: String {
            switch self {
            case .golden: return "GOLDEN HOUR"
            case .blue: return "BLUE HOUR"
            }
        }
    }

    enum WuhanNowSlot: Equatable {
        case guozao
        case explore
        case sunset
        case evening

        static func from(hour: Int, minute: Int) -> WuhanNowSlot {
            let mins = hour * 60 + minute
            switch mins {
            case (6 * 60)..<(10 * 60 + 30): return .guozao
            case (10 * 60 + 30)..<(16 * 60 + 30): return .explore
            case (16 * 60 + 30)..<(19 * 60 + 30): return .sunset
            default: return .evening
            }
        }

        var badge: String {
            switch self {
            case .guozao: return "GUOZAO · 06:00–10:30"
            case .explore: return "DAYTIME · EXPLORE"
            case .sunset: return "RIVERFRONT · SUNSET"
            case .evening: return "EVENING · WUHAN"
            }
        }

        var promptTitle: String {
            switch self {
            case .guozao: return "Guozao Time · Order at the Stall"
            case .explore: return "Explore the Three Towns"
            case .sunset: return "Golden Hour along the Yangtze"
            case .evening: return "Evening Walk & Back to Hotel"
            }
        }
    }

    let seasonID: String
    let seasonName: String
    let temperatureC: Int
    let windMetersPerSecond: Double
    let goldenStart: Date
    let sunset: Date
    let blueEnd: Date
    /// 0 = Golden Hour, 1 = Blue Hour, interpolated across the sunset window.
    let phase: Double
    let stage: Stage

    /// Golden Hour opens 55 minutes before sunset; Blue Hour closes 30 minutes
    /// after it. These are the same windows the footer prints.
    static let goldenLeadMinutes = 55
    static let blueTailMinutes = 30

    /// The card is about Wuhan's sky, so it must always render on Wuhan time.
    /// A traveller landing in airplane mode may have the phone still on a
    /// foreign timezone; `Calendar.current` would then show the wrong phase.
    static let wuhanTimeZone: TimeZone = TimeZone(identifier: "Asia/Shanghai")
        ?? TimeZone(secondsFromGMT: 8 * 3600)
        ?? .current

    static var wuhanCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = wuhanTimeZone
        return calendar
    }

    static func make(date: Date = Date(), calendar: Calendar = YangtzeSunsetModel.wuhanCalendar) -> YangtzeSunsetModel {
        var wuhan = calendar
        wuhan.timeZone = wuhanTimeZone
        let components = wuhan.dateComponents([.hour, .minute, .month], from: date)
        let hour = components.hour ?? 12
        let minute = components.minute ?? 0
        let month = components.month ?? 1
        let minutes = hour * 60 + minute

        let seasonID = seasonID(forMonth: month)
        let weather = cachedWeather
        let season = weather?.seasons.first { $0.id == seasonID }
        let range = season.flatMap { celsiusRange(from: $0.temperatureRange) }
            ?? fallbackRanges[seasonID]
            ?? (low: 10, high: 28)
        let midpoint = (range.low + range.high) / 2

        let sunsetMinute = sunsetMinuteOfDay(forMonth: month)
        let goldenStartMinute = sunsetMinute - goldenLeadMinutes
        let blueEndMinute = sunsetMinute + blueTailMinutes

        let stage: Stage
        let rawPhase: Double
        if minutes < 5 * 60 {
            // Late-night afterglow keeps the settled blue-hour end state.
            stage = .blue
            rawPhase = 1
        } else if minutes < goldenStartMinute {
            // Daytime previews the upcoming Golden Hour.
            stage = .golden
            rawPhase = 0
        } else if minutes < sunsetMinute {
            stage = .golden
            rawPhase = 0.5 * Double(minutes - goldenStartMinute) / Double(goldenLeadMinutes)
        } else if minutes < blueEndMinute {
            stage = .blue
            rawPhase = 0.5 + 0.5 * Double(minutes - sunsetMinute) / Double(blueTailMinutes)
        } else {
            stage = .blue
            rawPhase = 1
        }

        let startOfDay = wuhan.startOfDay(for: date)
        func moment(_ minuteOfDay: Int) -> Date {
            wuhan.date(byAdding: .minute, value: minuteOfDay, to: startOfDay) ?? date
        }

        return YangtzeSunsetModel(
            seasonID: seasonID,
            seasonName: season?.name ?? seasonID.capitalized,
            temperatureC: Int(midpoint.rounded()),
            windMetersPerSecond: windMetersPerSecond(forSeasonID: seasonID),
            goldenStart: moment(goldenStartMinute),
            sunset: moment(sunsetMinute),
            blueEnd: moment(blueEndMinute),
            phase: min(max(rawPhase, 0), 1),
            stage: stage
        )
    }

    // MARK: Static offline tables

    /// Approximate Wuhan (30.6°N) sunset times by month, local China time.
    static func sunsetMinuteOfDay(forMonth month: Int) -> Int {
        switch month {
        case 1: return 17 * 60 + 33
        case 2: return 18 * 60 + 6
        case 3: return 18 * 60 + 30
        case 4: return 18 * 60 + 52
        case 5: return 19 * 60 + 13
        case 6: return 19 * 60 + 26
        case 7: return 19 * 60 + 24
        case 8: return 18 * 60 + 58
        case 9: return 18 * 60 + 22
        case 10: return 17 * 60 + 48
        case 11: return 17 * 60 + 26
        case 12: return 17 * 60 + 21
        default: return 17 * 60 + 45
        }
    }

    static func seasonID(forMonth month: Int) -> String {
        switch month {
        case 3...5: return "spring"
        case 6...8: return "summer"
        case 9...11: return "autumn"
        default: return "winter"
        }
    }

    /// Typical seasonal river-breeze baseline in m/s (not a live reading).
    /// Deliberately constant so the figure never moves while the glow breathes.
    static func windMetersPerSecond(forSeasonID id: String) -> Double {
        switch id {
        case "spring": return 2.8
        case "summer": return 2.1
        case "autumn": return 2.6
        case "winter": return 3.2
        default: return 2.6
        }
    }

    static func clockString(for date: Date, calendar: Calendar = YangtzeSunsetModel.wuhanCalendar) -> String {
        var wuhan = calendar
        wuhan.timeZone = wuhanTimeZone
        let parts = wuhan.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    static func windString(_ metersPerSecond: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), metersPerSecond)
    }

    // MARK: Bundled weather-guide loading

    private static let fallbackRanges: [String: (low: Double, high: Double)] = [
        "spring": (10, 25),
        "summer": (25, 38),
        "autumn": (10, 28),
        "winter": (0, 12)
    ]

    private static let cachedWeather: WeatherGuideData? = loadBundledWeather()

    private static func loadBundledWeather() -> WeatherGuideData? {
        guard let url = ContentClient.shared.latestBundledContentURL(for: "weather-guide"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WeatherGuideData.self, from: data)
    }

    /// Pulls the first two Celsius values out of strings like
    /// "10°C - 28°C (50°F - 82°F)".
    private static func celsiusRange(from raw: String) -> (low: Double, high: Double)? {
        let pattern = #"(\d+)\s*°C"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let matches = regex.matches(in: raw, range: NSRange(raw.startIndex..., in: raw))
        guard matches.count >= 2,
              let first = Range(matches[0].range(at: 1), in: raw),
              let second = Range(matches[1].range(at: 1), in: raw),
              let low = Double(raw[first]),
              let high = Double(raw[second]) else { return nil }
        return (low, high)
    }
}

// MARK: - Card

/// 江滩日落与江风呼吸 + `Wuhan Now` 活态首屏：
/// 关闭无意义的 20/30fps 双 `TimelineView` 持续重绘，改为零电耗静态梯度 + 按武汉时间（CST）
/// 自动切换实用入口（过早点菜板 / 离线地图 / 回酒店打车卡）。
struct YangtzeSunsetCard: View {
    var onOpenGuozao: (() -> Void)? = nil
    var onOpenHotelTaxi: (() -> Void)? = nil
    var onOpenMap: (() -> Void)? = nil

    var body: some View {
        TimelineView(.periodic(from: .now, by: 300)) { context in
            let nowModel = YangtzeSunsetModel.make(date: context.date)
            let parts = YangtzeSunsetModel.wuhanCalendar.dateComponents([.hour, .minute], from: context.date)
            let slot = YangtzeSunsetModel.WuhanNowSlot.from(hour: parts.hour ?? 12, minute: parts.minute ?? 0)
            YangtzeSunsetCardBody(
                model: nowModel,
                slot: slot,
                onOpenGuozao: onOpenGuozao,
                onOpenHotelTaxi: onOpenHotelTaxi,
                onOpenMap: onOpenMap
            )
        }
    }
}

private struct YangtzeSunsetCardBody: View {
    let model: YangtzeSunsetModel
    let slot: YangtzeSunsetModel.WuhanNowSlot
    let onOpenGuozao: (() -> Void)?
    let onOpenHotelTaxi: (() -> Void)?
    let onOpenMap: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var cardRadius: CGFloat { DesignSystem.Radius.lg }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Text(slot.promptTitle)
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(DesignSystem.textPrimary)
                .padding(.top, DesignSystem.Space.xs)
                .accessibilityAddTraits(.isHeader)

            Text("江滩日落与江风呼吸 · \(model.seasonName) averages")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)
                .padding(.top, 2)

            metrics
                .padding(.top, DesignSystem.Space.sm)

            YangtzeSilkStrip(phase: model.phase, reduceMotion: reduceMotion)
                .padding(.top, DesignSystem.Space.xs)

            footer
                .padding(.top, 2)

            if onOpenGuozao != nil || onOpenHotelTaxi != nil || onOpenMap != nil {
                contextualActions
                    .padding(.top, DesignSystem.Space.sm)
            }
        }
        .padding(DesignSystem.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .fill(DesignSystem.surface)
                .overlay {
                    YangtzeSunsetBackdrop(
                        phase: model.phase,
                        reduceMotion: reduceMotion
                    )
                }
                .shadow(color: DesignSystem.cardShadow, radius: 10, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .strokeBorder(DesignSystem.hairline, lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("yangtzeSunsetCard")
    }

    @ViewBuilder
    private var contextualActions: some View {
        HStack(spacing: DesignSystem.Space.xs) {
            if let onOpenGuozao {
                Button {
                    Haptic.selection()
                    onOpenGuozao()
                } label: {
                    Label("Order Guozao", systemImage: "takeoutbag.and.cup.and.straw.fill")
                        .font(DesignSystem.Typeface.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .background(
                            Capsule().fill(slot == .guozao ? DesignSystem.accent : DesignSystem.surfaceMuted)
                        )
                        .foregroundStyle(slot == .guozao ? DesignSystem.textOnAccent : DesignSystem.textPrimary)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("wuhanNow.guozao")
            }

            if let onOpenMap {
                Button {
                    Haptic.selection()
                    onOpenMap()
                } label: {
                    Label("Offline Map", systemImage: "map.fill")
                        .font(DesignSystem.Typeface.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .background(
                            Capsule().fill((slot == .explore || slot == .sunset) ? DesignSystem.accent : DesignSystem.surfaceMuted)
                        )
                        .foregroundStyle((slot == .explore || slot == .sunset) ? DesignSystem.textOnAccent : DesignSystem.textPrimary)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("wuhanNow.map")
            }

            if let onOpenHotelTaxi {
                Button {
                    Haptic.selection()
                    onOpenHotelTaxi()
                } label: {
                    Label("Hotel Card", systemImage: "bed.double.fill")
                        .font(DesignSystem.Typeface.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .background(
                            Capsule().fill(slot == .evening ? DesignSystem.accent : DesignSystem.surfaceMuted)
                        )
                        .foregroundStyle(slot == .evening ? DesignSystem.textOnAccent : DesignSystem.textPrimary)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("wuhanNow.hotel")
            }
            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        HStack(spacing: DesignSystem.Space.xs) {
            Text("YANGTZE RIVERFRONT")
                .font(DesignSystem.Typeface.overline)
                .tracking(1.6)
                .foregroundStyle(DesignSystem.accent)

            Spacer(minLength: 0)

            HStack(spacing: 5) {
                Circle()
                    .fill(YangtzeTone.line(phase: model.phase).color(opacity: 0.9))
                    .frame(width: 5, height: 5)
                Text(model.stage.label)
                    .font(DesignSystem.Typeface.overline)
                    .tracking(1.3)
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textSecondary)
            }
        }
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: DesignSystem.Space.lg) {
            metric(
                value: "\(model.temperatureC)",
                unit: "°C",
                label: "Avg seasonal air"
            )
            metric(
                value: YangtzeSunsetModel.windString(model.windMetersPerSecond),
                unit: "m/s",
                label: "Typical breeze"
            )
            Spacer(minLength: 0)
        }
    }

    private func metric(value: String, unit: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textPrimary)
                Text(unit)
                    .font(DesignSystem.Typeface.caption)
                    .monospacedDigit()
                    .foregroundStyle(DesignSystem.textSecondary)
            }
            Text(label.uppercased())
                .font(DesignSystem.Typeface.overline)
                .tracking(1.2)
                .foregroundStyle(DesignSystem.textTertiary)
        }
        // 横向必须是 false：`horizontal: true` 让这一段按理想宽度排版，
        // 320pt 的 SE 上「AVG SEASONAL AIR」这类带字距的标签会直接画出卡片边界。
        .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        HStack(spacing: DesignSystem.Space.xs) {
            timeLabel("Golden", model.goldenStart)
            Text("·").foregroundStyle(DesignSystem.textTertiary)
            timeLabel("Sunset", model.sunset)
            Text("·").foregroundStyle(DesignSystem.textTertiary)
            timeLabel("Blue", model.blueEnd)
            Text("CST")
                .font(DesignSystem.Typeface.caption2.weight(.semibold))
                .foregroundStyle(DesignSystem.textSecondary)
                .accessibilityLabel("China Standard Time")
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private func timeLabel(_ label: String, _ date: Date) -> some View {
        Text("\(label) \(YangtzeSunsetModel.clockString(for: date))")
            .font(DesignSystem.Typeface.caption2)
            .monospacedDigit()
            .foregroundStyle(DesignSystem.textTertiary)
    }

    private var accessibilitySummary: String {
        let stageText = model.stage == .golden ? "Golden hour" : "Blue hour"
        let wind = YangtzeSunsetModel.windString(model.windMetersPerSecond)
        let sunset = YangtzeSunsetModel.clockString(for: model.sunset)
        return "Yangtze sunset and river breeze. 江滩日落与江风呼吸. "
            + "\(stageText). Average seasonal air \(model.temperatureC) degrees Celsius, "
            + "typical river breeze \(wind) metres per second. Sunset \(sunset) CST, China Standard Time."
    }
}

// MARK: - Shared breathing

/// Exact sine breathing for the glow and river lines only. Period sits in the
/// 4–8s band; Reduce Motion freezes on a composed static frame.
enum YangtzeBreath {
    static let period: TimeInterval = 6.4
    static let staticValue: Double = 0.6

    static func value(at date: Date, reduceMotion: Bool) -> Double {
        if reduceMotion { return staticValue }
        let t = date.timeIntervalSinceReferenceDate
        return 0.5 + 0.5 * sin(2 * Double.pi * t / period)
    }
}

// MARK: - Palette

private struct YangtzeRGB {
    let r: Double
    let g: Double
    let b: Double

    func mixed(with other: YangtzeRGB, amount: Double) -> YangtzeRGB {
        let t = min(max(amount, 0), 1)
        return YangtzeRGB(
            r: r + (other.r - r) * t,
            g: g + (other.g - g) * t,
            b: b + (other.b - b) * t
        )
    }

    func color(opacity: Double) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

private enum YangtzeTone {
    /// Warm Golden Hour amber (#DF9C58), held near 68% saturation.
    static let golden = YangtzeRGB(r: 0.875, g: 0.612, b: 0.345)
    /// The rose transition between the two hours.
    static let rose = YangtzeRGB(r: 0.827, g: 0.478, b: 0.396)
    /// Deep Blue Hour indigo.
    static let blue = YangtzeRGB(r: 0.247, g: 0.353, b: 0.573)

    static func warm(phase: Double) -> YangtzeRGB {
        golden.mixed(with: rose, amount: phase * 2)
    }

    static func cool(phase: Double) -> YangtzeRGB {
        rose.mixed(with: blue, amount: (phase - 0.5) * 2)
    }

    static func line(phase: Double) -> YangtzeRGB {
        golden.mixed(with: blue, amount: phase)
    }
}

// MARK: - Backdrop (gradient wash + breathing horizon glow)

private struct YangtzeSunsetBackdrop: View {
    let phase: Double
    let reduceMotion: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // 静态优雅渐变渲染，彻底关闭 20fps 持续重绘，显著降低首页 GPU 与电池消耗。
        Canvas { canvasContext, size in
            draw(in: &canvasContext, size: size, breath: YangtzeBreath.staticValue)
        }
        .overlay {
            DesignSystem.packFill("rw-sunset-skyline", opacity: 0.45)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, breath: Double) {
        guard size.width > 0, size.height > 0 else { return }
        let isDark = colorScheme == .dark

        let warm = YangtzeTone.warm(phase: phase)
        let cool = YangtzeTone.cool(phase: phase)
        let warmAlpha = isDark ? 0.20 : 0.13
        let midAlpha = isDark ? 0.16 : 0.10
        let coolAlpha = isDark ? 0.20 : 0.11

        let stops = Gradient(stops: [
            .init(color: warm.color(opacity: warmAlpha), location: 0),
            .init(color: YangtzeTone.rose.color(opacity: midAlpha), location: 0.55),
            .init(color: cool.color(opacity: coolAlpha), location: 1)
        ])
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                stops,
                startPoint: CGPoint(x: size.width, y: 0),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )

        // Horizon glow behind the river lines: the only backdrop element
        // that breathes, and only in opacity.
        let center = CGPoint(x: size.width * 0.80, y: size.height * 0.62)
        let radius = max(size.width, size.height) * 0.62
        let glowTone = YangtzeTone.golden.mixed(with: YangtzeTone.blue, amount: phase * 0.85)
        let baseGlow = isDark ? 0.12 : 0.10
        let glowAlpha = baseGlow * (0.72 + 0.38 * breath)
        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(colors: [
                glowTone.color(opacity: glowAlpha),
                glowTone.color(opacity: 0)
            ]),
            center: center,
            startRadius: 0,
            endRadius: radius
        )
        let glowRect = CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        context.fill(Path(ellipseIn: glowRect), with: shading)
    }
}

// MARK: - Silk wind/temperature curves + precision ruler

private struct YangtzeSilkStrip: View {
    let phase: Double
    let reduceMotion: Bool
    @Environment(\.colorScheme) private var colorScheme

    private static let stripHeight: CGFloat = 50

    var body: some View {
        // 静态江风丝线与精密标尺，取消 30fps 空转刷新。
        Canvas { canvasContext, size in
            drawSilk(in: &canvasContext, size: size, breath: YangtzeBreath.staticValue)
            drawRuler(in: &canvasContext, size: size, isDark: colorScheme == .dark)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.stripHeight)
        .accessibilityHidden(true)
    }

    private func drawSilk(in context: inout GraphicsContext, size: CGSize, breath: Double) {
        guard size.width > 0, size.height > 0 else { return }
        let isDark = colorScheme == .dark
        let tone = YangtzeTone.line(phase: phase)
        // Gentle vertical drift (±1.2pt) on the river lines only.
        let shift = CGFloat((breath - 0.5) * 2.4)

        let mainOpacity = (isDark ? 0.66 : 0.54) * (0.90 + 0.20 * breath)
        context.stroke(
            silkPath(in: size, index: 0, shift: shift),
            with: .color(tone.color(opacity: mainOpacity)),
            style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
        )

        let parallelBase = (isDark ? 0.28 : 0.22) * (0.85 + 0.30 * breath)
        for index in 1...9 {
            let fade = 1.0 - Double(index) * 0.095
            context.stroke(
                silkPath(in: size, index: index, shift: shift),
                with: .color(tone.color(opacity: parallelBase * fade)),
                style: StrokeStyle(lineWidth: 0.5, lineCap: .round)
            )
        }
    }

    /// One main wind curve with nine parallel 0.5pt echoes below it.
    private func silkPath(in size: CGSize, index: Int, shift: CGFloat) -> Path {
        let steps = 40
        let centerY: CGFloat = 11 + CGFloat(index) * 2.0
        let amplitude: CGFloat = 4.2 * (1.0 - CGFloat(index) * 0.04)

        var path = Path()
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let swell = sin(t * .pi * 1.25 - 0.45) * 0.70
                + sin(t * .pi * 2.9 + 0.80) * 0.22
                + t * 0.12
            let x = size.width * CGFloat(t)
            let y = centerY + shift + CGFloat(swell) * amplitude
            if step == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        return path
    }

    /// Bottom precision ruler: 0.5pt baseline and 0.5pt ticks every 6pt, with
    /// every fifth tick taller. Static, never breathes.
    private func drawRuler(in context: inout GraphicsContext, size: CGSize, isDark: Bool) {
        let rulerY = size.height - 6.0
        let ink = DesignSystem.textPrimary

        var baseline = Path()
        baseline.move(to: CGPoint(x: 0, y: rulerY))
        baseline.addLine(to: CGPoint(x: size.width, y: rulerY))
        context.stroke(
            baseline,
            with: .color(ink.opacity(isDark ? 0.20 : 0.14)),
            style: StrokeStyle(lineWidth: 0.5, lineCap: .butt)
        )

        var ticks = Path()
        let spacing: CGFloat = 6.0
        var index = 0
        var x: CGFloat = 0
        while x <= size.width + 0.01 {
            let major = index % 5 == 0
            let height: CGFloat = major ? 6.0 : 3.0
            ticks.move(to: CGPoint(x: x, y: rulerY))
            ticks.addLine(to: CGPoint(x: x, y: rulerY - height))
            x += spacing
            index += 1
        }
        context.stroke(
            ticks,
            with: .color(ink.opacity(isDark ? 0.30 : 0.22)),
            style: StrokeStyle(lineWidth: 0.5, lineCap: .butt)
        )
    }
}
