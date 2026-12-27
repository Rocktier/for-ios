import SwiftUI

/// 类 GitHub 贡献图的投入热力图。
/// 行 = 星期（7 行），列 = 周，从旧到新、自左向右；
/// 首列按系统 firstWeekday 对齐，尾列补齐当前周（未来日画幽灵格占位——
/// 行业惯例：GitHub 贡献图右缘对齐、日历类画空心占位；矩形轮廓一眼可读，
/// 今天自然落在最右列，本周进度一目了然）。
/// 超过一屏宽度时可横向滚动（年度视图用）。
public struct HeatmapView: View {
    let data: [Date: TimeInterval]
    let accent: Color
    let days: Int
    /// 窗口最旧的这几天画成锁格（免费版只放开最近 N 天）。0 = 全放开。
    ///
    /// 免费版以前是直接少画 335 格：6 列小块孤零零贴在左边，看着像加载失败，
    /// 而不是「你的历史比这长」。格架画满、前面的锁起来，限制才读得出是限制。
    var lockedDays: Int
    var cellSize: CGFloat
    var spacing: CGFloat
    /// 进场按列错落淡入（每列 0.015s）。UI 测试/ReduceMotion 时关掉，直接落位。
    var animated: Bool
    var onCellChange: ((Date?) -> Void)?

    @State private var revealed = false
    @State private var selectedDay: Date?

    public init(
        data: [Date: TimeInterval],
        accent: Color,
        days: Int = 30,
        lockedDays: Int = 0,
        cellSize: CGFloat = 10,
        spacing: CGFloat = 3,
        animated: Bool = false,
        onCellChange: ((Date?) -> Void)? = nil
    ) {
        self.data = data
        self.accent = accent
        self.days = days
        self.lockedDays = lockedDays
        self.cellSize = cellSize
        self.spacing = spacing
        self.animated = animated
        self.onCellChange = onCellChange
    }

    /// 强度：1 小时为满格。
    private func intensity(_ seconds: TimeInterval) -> Double {
        min(1, seconds / 3600)
    }

    /// 单日格。锁格是虚线空心：既区别于「没练」（实心最淡一档），也区别于「未来」（幽灵实心灰）。
    @ViewBuilder
    private func cell(day: Date, locked: Bool) -> some View {
        if locked {
            RoundedRectangle(cornerRadius: 2)
                .strokeBorder(
                    Color.primary.opacity(0.16),
                    style: StrokeStyle(lineWidth: 1, dash: [2, 2])
                )
                .frame(width: cellSize, height: cellSize)
        } else {
            RoundedRectangle(cornerRadius: 2)
                .fill(accent.opacity(0.12 + 0.88 * intensity(data[day] ?? 0)))
                .frame(width: cellSize, height: cellSize)
        }
    }

    public var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let ordered = (0..<days).reversed().compactMap {
            cal.date(byAdding: .day, value: -$0, to: today)
        }
        // 首列空格数：让第一天落在正确的星期行上
        let leadingBlanks: Int = {
            guard let first = ordered.first else { return 0 }
            return (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        }()
        // 尾部幽灵格：补齐当前周（今天之后的未来日）
        let todayOffset = (cal.component(.weekday, from: today) - cal.firstWeekday + 7) % 7
        let trailingGhosts = ordered.isEmpty ? 0 : 6 - todayOffset
        let rows = Array(
            repeating: GridItem(.fixed(cellSize), spacing: spacing),
            count: 7
        )
        VStack(alignment: .leading, spacing: 6) {
            if let selectedDay {
                let seconds = data[selectedDay] ?? 0
                Text(selectedValue(seconds))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("heatmap.selection")
            }
            ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: rows, spacing: spacing) {
                ForEach(0..<(leadingBlanks + ordered.count + trailingGhosts), id: \.self) { i in
                    if i < leadingBlanks {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(.clear)
                            .frame(width: cellSize, height: cellSize)
                    } else if i < leadingBlanks + ordered.count {
                        let dayIndex = i - leadingBlanks
                        cell(day: ordered[dayIndex], locked: dayIndex < lockedDays)
                            .opacity(revealed ? 1 : 0)
                            .animation(columnAnimation(i), value: revealed)
                    } else {
                        // 幽灵格：未来日占位（与全 App 未选中填充色 token 一致）
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.primary.opacity(0.05))
                            .frame(width: cellSize, height: cellSize)
                            .opacity(revealed ? 1 : 0)
                            .animation(columnAnimation(i), value: revealed)
                    }
                }
            }
            .coordinateSpace(name: "heatmapGrid")
            // 长按后拖动 Scrub：轻划横向滚动永远优先，不抢 ScrollView 手势。
            .gesture(
                LongPressGesture(minimumDuration: 0.22)
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("heatmapGrid")))
                    .onChanged { value in
                        guard case .second(true, let drag?) = value else { return }
                        let index = cellIndex(at: drag.location)
                        let dayIndex = index - leadingBlanks
                        guard dayIndex >= lockedDays, dayIndex < ordered.count else { return }
                        let day = ordered[dayIndex]
                        if day != selectedDay {
                            selectedDay = day
                            onCellChange?(day)
                        }
                    }
                    .onEnded { _ in
                        selectedDay = nil
                        onCellChange?(nil)
                    }
            )
            }
            // 免费版格架画满一年、最旧的 335 天锁在左侧：默认停在最左会把
            // 真正放开的最近 30 天推到屏幕外（看起来像「一格都没点亮」）。
            // 有锁格时落到尾端，让最近 30 天的已练习格首屏可见。
            .defaultScrollAnchor(lockedDays > 0 ? UnitPoint.trailing : nil)
        }
        .onAppear { revealed = true }
        .accessibilityElement(children: .ignore)
        // 显式 Text 重载：字符串重载是原文直出，读屏不会查表
        // 读出来只报真看得见的天数：格架画满一年，锁着的那段不算在里面。
        .accessibilityLabel(Text("Practice heatmap for the last \(days - lockedDays) days"))
        .accessibilityValue(Text(selectedDay.map { selectedValue(data[$0] ?? 0) } ?? ""))
    }

    private func cellIndex(at location: CGPoint) -> Int {
        let step = cellSize + spacing
        let column = max(0, Int(location.x / step))
        let row = min(6, max(0, Int(location.y / step)))
        return column * 7 + row
    }

    private func selectedValue(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 60 {
            return "\(minutes) min"
        }
        return String(format: "%.1f h", seconds / 3600)
    }

    /// 每列（7 行）延迟 0.015s：自左向右的极轻错落，不是波浪。
    private func columnAnimation(_ index: Int) -> Animation? {
        guard animated else { return nil }
        return .easeOut(duration: 0.28).delay(Double(index / 7) * 0.015)
    }
}
