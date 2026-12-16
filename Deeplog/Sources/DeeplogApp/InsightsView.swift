import DeeplogCore
import DeeplogData
import SwiftUI
import DeeplogUI
import Charts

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
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Honest evidence card")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Master receipt")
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
            title: String(localized: "Master receipt"),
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
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("Annual focus rings") {
                    Button("Share") {
                        showAnnualPoster = true
                    }
                    .font(.caption.weight(.medium))
                }
                Button {
                    showAnnualPoster = true
                } label: {
                    HStack(spacing: 16) {
                        AnnualRingCanvas(days: days, accent: theme.accent, lineWidth: 1.5)
                            .frame(width: 112, height: 112)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(String(year))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text("Your year in focus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(activeDays) days")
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
            }
        }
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
        VStack(spacing: 8) {
            Text("Nothing recorded yet")
                .font(.subheadline.weight(.medium))
            Text("Finish one session and this page starts filling in — totals, the days you showed up, and where the hours went.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 40)
        .padding(.top, 80)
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
                days: showYear ? 365 : 30,
                animated: chartAnimated
            )
            .frame(height: 7 * 13)
            if !app.isUnlocked {
                Button {
                    app.paywallContext = .fullHistory
                } label: {
                    Text("30-day window on the free plan — unlock for a full year.")
                        .font(.caption2)
                        .foregroundStyle(theme.accent)
                        .multilineTextAlignment(.leading)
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
        .font(.caption.weight(.medium))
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
                .font(.caption.weight(.medium))
                .accessibilityIdentifier("insights-share-month")
            }
            MonthlyTrendChart(monthly: monthlyBars, accent: theme.accent, animated: chartAnimated)
            if monthlyBars.contains(where: { $0.hours > 0 }) {
                Text(monthToDateLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        app.projects.reduce(0) { $0 + app.totalHours(of: $1) }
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
                in: app.sessions,
                at: app.now
            )
            let label = day.formatted(.dateTime.weekday(.narrow))
            return (label, hours)
        }
    }

    private var segments: [(title: String, share: Double, hours: Double, color: Color)] {
        let dist = app.distribution()
        let hours = app.hoursByProject()
        return app.activeProjects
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
                in: app.sessions,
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
