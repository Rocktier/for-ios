import DeeplogCore
import DeeplogData
import SwiftUI
import DeeplogUI

/// Insights（R1Q10）：总时长+活跃天数 → 热力图 → 本周趋势 → 项目分布。
struct InsightsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showMonthlyPoster = false
    @State private var showAnnualPoster = false
    @State private var showEvidenceCard = false

    /// 图表进场动效：ReduceMotion 与 UI 走查下直接落位。
    private var chartAnimated: Bool {
        !reduceMotion && !AmbientMotion.isUITesting
    }

    var body: some View {
        ScrollView {
            if app.sessions.isEmpty {
                emptyState
            } else {
                VStack(alignment: .leading, spacing: 28) {
                    totalSection
                    evidenceCardEntry
                    annualRingSection
                    heatmapSection
                    trendSection
                    monthlySection
                    rhythmSection
                    distributionSection
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
        }
        .background(theme.background)
        .sheet(isPresented: $showMonthlyPoster) {
            monthlyPoster
                .applyTheme(theme)
        }
        .sheet(isPresented: $showAnnualPoster) {
            annualPosterSheet
                .applyTheme(theme)
        }
        .sheet(isPresented: $showEvidenceCard) {
            evidencePoster
                .applyTheme(theme)
        }
    }

    /// 诚实证据卡入口：总账式小票，所有数字来自真实会话（不估算、不四舍五入）。
    private var evidenceCardEntry: some View {
        Button {
            showEvidenceCard = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "doc.plaintext")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.accentText)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your full record")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Every session on one card")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.foreground.opacity(0.05))
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("insights-evidence-card")
    }

    /// 证据卡海报 sheet：默认落在证据卡模板，可切回会话海报，走既有导出路径。
    @ViewBuilder
    private var evidencePoster: some View {
        let card = app.evidenceCard()
        SharePosterSheet(
            theme: theme,
            title: String(localized: "Your full record"),
            hours: card.totalHours,
            targetHours: nil,
            focusLine: nil,
            dateText: Format.posterStamp(app.now),
            annual: nil,
            evidence: card,
            initialTemplate: .evidence
        )
    }

    @ViewBuilder
    private var annualRingSection: some View {
        let year = Calendar.current.component(.year, from: app.now)
        let days = Aggregation.annualRings(year: year, sessions: app.sessions, calendar: .current, now: app.now)
        let activeDays = days.filter { $0.hours > 0 }.count
        if activeDays > 0 {
            // 免费版只放开热力图那 30 天，年轮取同一段：格架照旧画满一年（否则
            // 看不出少了什么），窗口外的日子留空，圆心压一把锁。
            let window = app.isUnlocked ? days : Array(days.suffix(PlanLimits.free.heatmapDays ?? 30))
            VStack(alignment: .leading, spacing: 10) {
                // 标题栏不再放 Share：正下方整张年卡本身就是同一个动作，
                // 两个相邻控件干同一件事只会让人怀疑点错了。
                sectionHeader("Annual focus rings")
                Button {
                    // 此前这里是免费可用的：同一份全年历史，热力图锁着、年轮却画满
                    // 整年还能一键导出高清海报，等于把付费项白送一遍。口径统一到闸门。
                    if app.isUnlocked {
                        showAnnualPoster = true
                    } else {
                        app.paywallContext = .fullHistory
                    }
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            AnnualRingCanvas(
                                days: app.isUnlocked ? days : blanked(days, keeping: window),
                                accent: theme.accent,
                                lineWidth: 1.5
                            )
                            if !app.isUnlocked {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 112, height: 112)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(String(year))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text("Your year in focus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            if app.isUnlocked {
                                Text("\(activeDays) days")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                // 与热力图那条入口同一句已翻译文案，不新增 8 语键，
                                // 也让两处限制读起来是同一个限制。
                                Text("30-day window on the free plan — unlock for a full year.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        // 卡片点下去是出海报，不是进详情页：用分享符号，
                        // 不写 chevron（那代表「还有一层页面」，也正是刚才那个标题按钮的活）。
                        // 免费版换成锁：它点开的本来就是 Paywall，不是海报。
                        Image(systemName: app.isUnlocked ? "square.and.arrow.up" : "lock.open")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(theme.accentText)
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(theme.foreground.opacity(0.05))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // 不加 accessibilityValue("Locked")：锁图标 + 那句 30 天说明本来就在
                // 按钮的朗读内容里，再补一个键还得翻 8 语。
            }
        }
    }

    /// 把免费版没放开的日子抹成 0 小时，环的骨架与刻度位置保持不变。
    /// 直接截断数组会让整圈环挤进 30 天，看着像数据坏了而不是权限到了边界。
    private func blanked(_ days: [AnnualRingDay], keeping window: [AnnualRingDay]) -> [AnnualRingDay] {
        let visible = Set(window.map(\.dayOfYear))
        return days.map { visible.contains($0.dayOfYear) ? $0 : AnnualRingDay(date: $0.date, dayOfYear: $0.dayOfYear, hours: 0) }
    }

    /// 年轮海报复用海报分享 sheet：模板默认落在年轮，可切回会话海报，
    /// 并直接 ShareLink / 存入相册导出。数据全部来自真实会话。
    @ViewBuilder
    private var annualPosterSheet: some View {
        let year = Calendar.current.component(.year, from: app.now)
        let days = Aggregation.annualRings(year: year, sessions: app.sessions, calendar: .current, now: app.now)
        let total = days.reduce(0) { $0 + $1.hours }
        let active = days.filter { $0.hours > 0 }.count
        SharePosterSheet(
            theme: theme,
            title: String(localized: "Your year in focus"),
            hours: total,
            targetHours: nil,
            focusLine: nil,
            dateText: String(year),
            annual: AnnualPosterData(
                year: year,
                days: days,
                totalHours: total,
                activeDays: active
            ),
            evidence: app.evidenceCard()
        )
    }

    /// 月度回顾海报：复用会话海报的版面，但内容换成一个月的账。
    /// 目标时长传 nil——月没有「目标」，拿它去比项目目标只会画出一小截。
    @ViewBuilder
    private var monthlyPoster: some View {
        let review = app.monthlyReview()
        let topTitle = app.projects.first { $0.id == review.topProjectId }?.title
        SharePosterSheet(
            theme: theme,
            title: review.monthStart.formatted(.dateTime.month(.wide)),
            hours: review.totalHours,
            targetHours: nil,
            focusLine: review.highlightFocus,
            dateText: review.monthStart.formatted(.dateTime.year()),
            milestoneLine: monthlyPosterNote(review: review, topTitle: topTitle)
        )
    }

    private func monthlyPosterNote(review: MonthlyReview, topTitle: String?) -> String? {
        guard let topTitle else { return nil }
        // 海报上的一行小字：项目名是用户数据，只有框架文字需要翻译。
        return String(localized: "\(topTitle) · \(Format.naturalDuration(hours: review.topProjectHours)) · \(review.activeDays) days")
    }

    /// 全空时不做零值仪表盘：一张全是 0 的图表比没有图表更让人失去信心。
    /// 只给一句说明「这里将来会有什么」，不催、不引导注册。
    private var emptyState: some View {
        VStack(spacing: 16) {
            // 与 Home 空态同一张场景图：这页此前是一坨居中小灰字，
            // 两个 tab 的空态长得毫无关系，素材明明已经入包却只有一处在用。
            EmptyStateSceneCard(name: "dl-scene-empty")
            Text("Nothing recorded yet")
                .font(.subheadline.weight(.medium))
            Text("Finish one session and this page starts filling in — totals, the days you showed up, and where the hours went.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 60)
    }

    // MARK: ① 总时长 + 活跃天数

    private var totalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
                StatBlock(value: Format.naturalDuration(hours: totalAll), label: String(localized: "Total invested"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                StatBlock(value: "\(app.activeDays())", label: String(localized: "Active days"))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            // 账本口径的一句话：这一年（免费版是这 30 天）有多少天真的坐下来练了。
            // 只给天数，不换算成连续、不提醒断签。
            Text(yearDayLine)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// 免费版只有 30 天的日历粒度，所以窗口跟着权限走，不假装能看到一整年。
    private var yearDayLine: String {
        let window = app.isUnlocked ? 365 : (PlanLimits.free.heatmapDays ?? 30)
        let days = app.practicedDays(inLast: window)
        // 两句整句，而不是「Practiced on N of」+「the last M days」拼起来：
        // 拼片段在中日文里没法重排语序（天数该在窗口前面），只能整句交给译文。
        // 英文输出与拆分前逐字一致。
        if window == 365 {
            return String(localized: "Practiced on \(days) of the last 365 days.")
        }
        return String(localized: "Practiced on \(days) of the last \(window) days.")
    }

    // MARK: ② 热力图（免费 30 天 / 付费可切 365）

    private var heatmapSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("HEATMAP") {
                if app.isUnlocked {
                    yearToggle
                }
            }
            HeatmapView(
                data: app.heatmap(days: showYear ? 365 : 30),
                accent: theme.accent,
                days: app.isUnlocked ? (showYear ? 365 : 30) : 365,
                lockedDays: app.lockedHeatmapDays,
                animated: chartAnimated
            )
            .frame(height: 7 * 13)
            if !app.isUnlocked {
                Button {
                    app.paywallContext = .fullHistory
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.open")
                            .font(.caption2)
                        Text("30-day window on the free plan — unlock for a full year.")
                            .font(.caption2)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(theme.accentText)
                    // 这是整页唯一的付费入口，裸 caption2 只有 11pt 高，撑到整行 44。
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @State private var showYear = false

    private var yearToggle: some View {
        Button(showYear ? LocalizedStringKey("30 days") : LocalizedStringKey("1 year")) {
            withAnimation { showYear.toggle() }
        }
        .buttonStyle(HeaderActionStyle(tint: theme.accentText))
    }

    // MARK: ③ 本周趋势（Swift Charts）

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("THIS WEEK")
            WeekTrendChart(daily: weekBars, accent: theme.accent)
        }
    }

    // MARK: ③b 近 12 个月投入（Phase 2 洞察深化）

    private var monthlySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("LAST 12 MONTHS") {
                Button("Share month") {
                    showMonthlyPoster = true
                }
                .buttonStyle(HeaderActionStyle(tint: theme.accentText))
                .accessibilityIdentifier("insights-share-month")
            }
            MonthlyTrendChart(monthly: monthlyBars, accent: theme.accent, animated: chartAnimated)
            if monthlyBars.contains(where: { $0.hours > 0 }) {
                Text(monthToDateLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !app.isUnlocked {
                Button {
                    app.paywallContext = .fullHistory
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.open")
                            .font(.caption2)
                        Text("30-day window on the free plan — unlock for a full year.")
                            .font(.caption2)
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(theme.accentText)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 「本月至今 vs 上月同期」一行。
    /// 明确写「same point last month」——拿半个月去比整月会得出「在退步」的假结论，
    /// 而这款产品的前提是记录不说谎。
    private var monthToDateLine: String {
        let comparison = app.monthToDate()
        let delta = comparison.delta
        let thisMonth = Format.naturalDuration(hours: comparison.thisMonth)
        // 两种整句（持平 / 有增减），同样是避免把 "level with" / "+1.2 h vs"
        // 这种半句当积木拼——中文要整句重排。英文输出与拆分前一致。
        if abs(delta) < 0.05 {
            return String(localized: "This month \(thisMonth) · level with the same point last month")
        }
        let sign = delta >= 0 ? "+" : "−"
        let amount = Format.naturalDuration(hours: abs(delta))
        // 先拼成一个变量再插值：两个相邻插值会生成两个占位符（%@%@），
        // 译文没法把它们合回一处。
        let change = "\(sign)\(amount)"
        return String(localized: "This month \(thisMonth) · \(change) vs the same point last month")
    }

    // MARK: ③c 节律画像（1.4：对标 Gentler Streak 的客观叙事）

    private var rhythmSection: some View {
        let window = app.cadenceWindowDays
        let dominant = app.dominantTimeOfDay()
        let commitment = app.deepModeCommitment()
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader("RHYTHM")
            if let dominant {
                Text("You log most of your time in the \(dominant.label.lowercased()).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Not enough entries yet to show when you usually sit down.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            // 只给账本数字：完成几次、中断几次。不给分数、不加评语。
            if commitment.total > 0 {
                Text("Deep Mode in the last \(window) days: \(commitment.completed) completed · \(commitment.interrupted) ended early.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: ④ 项目分布

    private var distributionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("DISTRIBUTION")
            if segments.isEmpty {
                Text("Track a few sessions to see your distribution.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                DistributionBar(segments: segments)
            }
        }
    }

    // MARK: - 数据

    private var totalAll: Double {
        let scoped = app.insightsSessions
        return app.projects.reduce(0) { $0 + Aggregation.totalHours(of: $1.id, in: scoped, at: app.now) }
    }

    private var weekBars: [(label: String, hours: Double)] {
        let cal = Calendar.current
        let weekStart = cal.dateInterval(of: .weekOfYear, for: app.now)?.start
            ?? cal.startOfDay(for: app.now)
        return (0..<7).map { offset in
            let day = cal.date(byAdding: .day, value: offset, to: weekStart)!
            let hours = Aggregation.hours(
                from: day,
                to: cal.date(byAdding: .day, value: 1, to: day)!,
                in: app.insightsSessions,
                at: app.now
            )
            let label = day.formatted(.dateTime.weekday(.narrow))
            return (label, hours)
        }
    }

    private var segments: [(title: String, share: Double, hours: Double, color: Color)] {
        let dist = app.distribution()
        let hours = app.hoursByProject()
        // 含已归档项目：与总时长 totalAll 同一集合，分布百分比加起来才是 100%。
        return app.projects
            .compactMap { project -> (title: String, share: Double, hours: Double, color: Color)? in
                guard let share = dist[project.id], share > 0 else { return nil }
                return (
                    title: project.title,
                    share: share,
                    hours: hours[project.id] ?? 0,
                    color: ProjectAccent.resolved(project.accentKey).color
                )
            }
            .sorted { $0.share > $1.share }
    }

    private var monthlyBars: [(label: String, hours: Double)] {
        let cal = Calendar.current
        let firstOfThisMonth = cal.date(from: cal.dateComponents([.year, .month], from: app.now))
            ?? cal.startOfDay(for: app.now)
        return (-11...0).map { offset in
            let start = cal.date(byAdding: .month, value: offset, to: firstOfThisMonth)!
            let end = cal.date(byAdding: .month, value: 1, to: start)!
            let hours = Aggregation.hours(
                from: start,
                to: end,
                in: app.insightsSessions,
                at: app.now
            )
            let label = start.formatted(.dateTime.month(.abbreviated))
            return (label, hours)
        }
    }

    // sectionHeader 收 LocalizedStringKey：Text(String) 是原文直出，不查表。
    private func sectionHeader<V: View>(_ title: LocalizedStringKey, @ViewBuilder trailing: () -> V = { EmptyView() }) -> some View {
        HStack {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                // 德语把 HEATMAP 拉成「JAHRESHEATMAP」、LAST 12 MONTHS 拉成
                // 「LETZTE 12 MONATE」，同行的 trailing 按钮会把标题挤成两行。
                // 缩字比换行体面，0.75 是这几条里最长的德语词刚好放下的比例。
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer()
            trailing()
        }
    }
}

// MARK: - 丝线包络趋势图（Canvas）

/// 丝线包络趋势图：1 条主曲线（opacity 0.85）+ 10 条 0.5pt 半透明平行丝线包络
/// （上下各 5 条，不透明度 0.28 → 0.06 递减，6s 低频正弦轻呼吸）+ 发光锚点
/// （3pt 实心核 + 10pt 0.25 光晕）+ Scrubbing 时的发光准星与垂直细线。
/// 主读数保持 monospacedDigit；Reduce Motion 冻结呼吸动画，但保留 Scrubbing。
struct SilkTrendChart: View {
    let points: [(label: String, hours: Double)]
    let accent: Color
    /// 0.45s 生长入场（easeOut，无 spring 过冲）。Reduce Motion / UI 走查直接落位。
    var animated: Bool = false
    var height: CGFloat = 130

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appearedAt: Date?
    @State private var selectedIndex: Int?

    private static let envelopeLevels = 5
    private static let envelopeStep: CGFloat = 5.5
    private static let breathPeriod: Double = 6.0
    private static let growDuration: Double = 0.55
    private static let plotLeft: CGFloat = 28
    private static let plotRight: CGFloat = 8
    private static let plotTop: CGFloat = 8
    private static let plotBottom: CGFloat = 22

    /// 连续呼吸守卫：Reduce Motion / UI 走查时冻结为静态帧。
    private var breathes: Bool {
        !reduceMotion && !AmbientMotion.isUITesting && points.count > 1
    }

    private var topValue: Double {
        let maxHours = points.map(\.hours).max() ?? 0
        return max(1, maxHours * 1.12)
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: !breathes)) { timeline in
                Canvas { context, size in
                    draw(in: &context, size: size, date: timeline.date)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        select(at: value.location, in: geo.size)
                    }
                    .onEnded { _ in
                        selectedIndex = nil
                    }
            )
        }
        .frame(height: height)
        .overlay(alignment: .topLeading) {
            if let index = selectedIndex, points.indices.contains(index) {
                let row = points[index]
                Text("\(row.label) · \(String(format: "%.1f h", row.hours))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }
        }
        .onAppear {
            guard animated, breathes, appearedAt == nil else { return }
            appearedAt = Date()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Text(verbatim: accessibilityValue))
        .accessibilityHint(Text("Adjust to explore each point"))
        .accessibilityAdjustableAction { direction in
            guard !points.isEmpty else { return }
            let current = selectedIndex ?? (points.count - 1)
            switch direction {
            case .increment:
                selectedIndex = min(points.count - 1, current + 1)
            case .decrement:
                selectedIndex = max(0, current - 1)
            @unknown default:
                break
            }
        }
    }

    /// VoiceOver 读数：未选中时报峰值（无峰值报总和），步进后报当前点。
    private var accessibilityValue: String {
        if let index = selectedIndex, points.indices.contains(index) {
            let row = points[index]
            return "\(row.label) · \(String(format: "%.1f h", row.hours))"
        }
        if let peak = points.max(by: { $0.hours < $1.hours }), peak.hours > 0 {
            return "\(peak.label) · \(String(format: "%.1f h", peak.hours))"
        }
        let total = points.reduce(0) { $0 + $1.hours }
        return String(format: "%.1f h", total)
    }

    private func select(at location: CGPoint, in size: CGSize) {
        guard !points.isEmpty else { return }
        let rect = plotRect(in: size)
        guard rect.width > 0,
              location.x >= rect.minX - 4,
              location.x <= rect.maxX + 4
        else { return }
        let relative = min(1, max(0, (location.x - rect.minX) / rect.width))
        let index = min(points.count - 1, Int(relative * CGFloat(points.count)))
        if selectedIndex != index {
            Haptics.selectionTick()
            selectedIndex = index
        }
    }

    // MARK: 绘制

    private func draw(in context: inout GraphicsContext, size: CGSize, date: Date) {
        let rect = plotRect(in: size)
        drawGuides(in: &context, rect: rect)
        drawXAxis(in: &context, rect: rect)
        guard !points.isEmpty else { return }

        let curvePoints = points.enumerated().map { index, point in
            pointPosition(index: index, value: point.hours, in: rect)
        }
        let grow = growFraction(at: date)
        let time = breathes ? date.timeIntervalSinceReferenceDate : 0
        let breath = breathes
            ? 1 + 0.16 * sin(time * 2 * Double.pi / Self.breathPeriod)
            : 1
        let spread = CGFloat(breath)

        // 10 条 0.5pt 平行丝线包络：上下各 5 条，不透明度 0.28 → 0.06 递减。
        for level in 1...Self.envelopeLevels {
            let baseOpacity = 0.28 - Double(level - 1) * 0.055
            let offset = Self.envelopeStep * CGFloat(level) * spread
            for sign in [-CGFloat(1), CGFloat(1)] {
                let shifted = curvePoints.map { point in
                    clamp(CGPoint(x: point.x, y: point.y + sign * offset), to: rect)
                }
                let path = smoothPath(through: shifted, in: rect).trimmedPath(from: 0, to: grow)
                context.stroke(
                    path,
                    with: .color(accent.opacity(baseOpacity)),
                    style: StrokeStyle(lineWidth: 0.5, lineCap: .round, lineJoin: .round)
                )
            }
        }

        // 主曲线：柔光底 + opacity 0.85 主线。
        if curvePoints.count > 1 {
            let mainPath = smoothPath(through: curvePoints, in: rect).trimmedPath(from: 0, to: grow)
            context.stroke(
                mainPath,
                with: .color(accent.opacity(0.14)),
                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                mainPath,
                with: .color(accent.opacity(0.85)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }

        // 单个发光锚点：静止时落在曲线末端，Scrubbing 时跟随发光准星。
        let focusIndex = selectedIndex ?? (curvePoints.count - 1)
        if curvePoints.indices.contains(focusIndex), grow >= 1 || selectedIndex != nil {
            let focusPoint = curvePoints[focusIndex]
            if selectedIndex != nil {
                drawCrosshair(in: &context, at: focusPoint, rect: rect)
            }
            drawAnchor(in: &context, at: focusPoint)
        }
    }

    private func drawGuides(in context: inout GraphicsContext, rect: CGRect) {
        let top = topValue
        for fraction in [0.0, 0.5, 1.0] where fraction > 0 {
            let y = rect.maxY - rect.height * CGFloat(fraction)
            var line = Path()
            line.move(to: CGPoint(x: rect.minX, y: y))
            line.addLine(to: CGPoint(x: rect.maxX, y: y))
            context.stroke(line, with: .color(accent.opacity(0.08)), style: StrokeStyle(lineWidth: 0.5))
            drawAxisText(
                String(format: "%.0f", top * fraction),
                in: &context,
                at: CGPoint(x: rect.minX - 6, y: y),
                anchor: .trailing
            )
        }
        drawAxisText("0", in: &context, at: CGPoint(x: rect.minX - 6, y: rect.maxY), anchor: .trailing)
    }

    /// 精密刻度尺：0.5pt 基线 + 全部槽位边界的 0.5pt 短竖线。
    private func drawXAxis(in context: inout GraphicsContext, rect: CGRect) {
        let count = points.count
        guard count > 0 else { return }
        let step = rect.width / CGFloat(count)
        var ruler = Path()
        ruler.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        ruler.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for i in 0...count {
            let x = rect.minX + step * CGFloat(i)
            ruler.move(to: CGPoint(x: x, y: rect.maxY))
            ruler.addLine(to: CGPoint(x: x, y: rect.maxY + 3))
        }
        context.stroke(ruler, with: .color(accent.opacity(0.20)), style: StrokeStyle(lineWidth: 0.5))
        for (index, point) in points.enumerated() {
            let x = rect.minX + step * (CGFloat(index) + 0.5)
            drawAxisText(point.label, in: &context, at: CGPoint(x: x, y: rect.maxY + 5), anchor: .top)
        }
    }

    private func drawAxisText(
        _ string: String,
        in context: inout GraphicsContext,
        at point: CGPoint,
        anchor: UnitPoint
    ) {
        var label = context.resolve(
            Text(verbatim: string).font(.system(size: 11).monospacedDigit())
        )
        label.shading = .color(.secondary)
        context.draw(label, at: point, anchor: anchor)
    }

    private func drawCrosshair(in context: inout GraphicsContext, at point: CGPoint, rect: CGRect) {
        var vertical = Path()
        vertical.move(to: CGPoint(x: point.x, y: rect.minY))
        vertical.addLine(to: CGPoint(x: point.x, y: rect.maxY))
        context.stroke(vertical, with: .color(accent.opacity(0.55)), style: StrokeStyle(lineWidth: 0.5))
        var horizontal = Path()
        horizontal.move(to: CGPoint(x: rect.minX, y: point.y))
        horizontal.addLine(to: CGPoint(x: rect.maxX, y: point.y))
        context.stroke(horizontal, with: .color(accent.opacity(0.25)), style: StrokeStyle(lineWidth: 0.5))
    }

    /// 发光锚点：3pt 实心核 + 10pt 0.25 光晕 + 柔和径向扩散。
    private func drawAnchor(in context: inout GraphicsContext, at point: CGPoint) {
        let glowRect = CGRect(x: point.x - 12, y: point.y - 12, width: 24, height: 24)
        context.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(colors: [accent.opacity(0.30), accent.opacity(0)]),
                center: point,
                startRadius: 0,
                endRadius: 12
            )
        )
        let haloRect = CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)
        context.fill(Path(ellipseIn: haloRect), with: .color(accent.opacity(0.25)))
        let coreRect = CGRect(x: point.x - 1.5, y: point.y - 1.5, width: 3, height: 3)
        context.fill(Path(ellipseIn: coreRect), with: .color(accent))
    }

    // MARK: 几何

    private func plotRect(in size: CGSize) -> CGRect {
        let width = max(1, size.width - Self.plotLeft - Self.plotRight)
        let height = max(1, size.height - Self.plotTop - Self.plotBottom)
        return CGRect(x: Self.plotLeft, y: Self.plotTop, width: width, height: height)
    }

    private func pointPosition(index: Int, value: Double, in rect: CGRect) -> CGPoint {
        let count = max(1, points.count)
        let step = rect.width / CGFloat(count)
        let x = rect.minX + step * (CGFloat(index) + 0.5)
        let ratio = CGFloat(min(1, max(0, value / topValue)))
        return CGPoint(x: x, y: rect.maxY - rect.height * ratio)
    }

    private func smoothPath(through points: [CGPoint], in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        guard points.count > 1 else { return path }
        for i in 0..<(points.count - 1) {
            let p0 = points[max(i - 1, 0)]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = points[min(i + 2, points.count - 1)]
            let c1 = clamp(CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6), to: rect)
            let c2 = clamp(CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6), to: rect)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }

    private func clamp(_ point: CGPoint, to rect: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, rect.minX), rect.maxX),
            y: min(max(point.y, rect.minY), rect.maxY)
        )
    }

    private func growFraction(at date: Date) -> CGFloat {
        guard animated, breathes else { return 1 }
        guard let start = appearedAt else { return 0 }
        let elapsed = max(0, date.timeIntervalSince(start))
        let raw = CGFloat(min(1, elapsed / Self.growDuration))
        return 1 - (1 - raw) * (1 - raw) * (1 - raw)
    }
}

/// 本周趋势：Canvas 丝线包络曲线 + 发光准星 Scrubbing。
struct WeekTrendChart: View {
    let daily: [(label: String, hours: Double)]
    let accent: Color

    var body: some View {
        SilkTrendChart(points: daily, accent: accent, height: 120)
            .accessibilityLabel(Text("THIS WEEK"))
    }
}

/// 近 12 个月趋势：Canvas 丝线包络曲线 + 发光准星 Scrubbing。
struct MonthlyTrendChart: View {
    let monthly: [(label: String, hours: Double)]
    let accent: Color
    /// 进场生长（0.45s easeOut）。UI 测试 / ReduceMotion 时直接落位，不做动画。
    var animated: Bool = false

    var body: some View {
        SilkTrendChart(points: monthly, accent: accent, animated: animated, height: 130)
            .accessibilityLabel(Text("LAST 12 MONTHS"))
    }
}
