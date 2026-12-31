import DeeplogCore
import DeeplogData
import SwiftUI
import DeeplogUI

/// 项目详情页（R2Q7 四段）：头部（名+goal+小环）→ 统计行（总/本月/连续）→
/// 会话时间线（按天分组）→ 导航栏编辑 + 补录。
struct ProjectDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    private let seed: Project

    init(project: Project) {
        self.seed = project
    }

    /// 实时项目（编辑/归档后随 AppModel 刷新；项目被删除时退回快照）。
    private var project: Project {
        app.projects.first { $0.id == seed.id } ?? seed
    }

    private enum DetailMode: String, CaseIterable {
        case timeline
        case dossier
    }

    @State private var detailMode: DetailMode = .timeline
    @State private var showManual = false
    @State private var showEdit = false
    @State private var confirmArchive = false
    @State private var showShare = false
    @State private var craftReceiptToShare: CraftReceiptData?
    /// 正在微调的历史会话（点行或左滑 Edit 都会进这里）。
    @State private var editingSession: PracticeSession?
    /// 等待确认删除的会话（左滑 Delete 触发，先问再删）。
    @State private var pendingDelete: PracticeSession?

    /// 海报数据源：最近一次 focus/note（record for yourself 的素材）。
    private var posterFocusLine: String? {
        app.sessions(of: project, limit: 1).first.flatMap { $0.focus ?? $0.note }
    }

    var body: some View {
        List {
            headerSection
            statsSection
            modeSwitcherSection
            if detailMode == .timeline {
                timelineSection
            } else {
                dossierSection
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.background)
        .navigationTitle(project.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showManual = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(Text("Add manual session"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showShare = true
                    } label: {
                        Label("Share poster", systemImage: "square.and.arrow.up")
                    }
                    Button("Edit project") { showEdit = true }
                    // 三元两支显式标 LocalizedStringKey（同上：避免与 Button(String) 重载撞歧义）
                    Button(
                        project.isArchived
                            ? LocalizedStringKey("Restore project")
                            : LocalizedStringKey("Archive project"),
                        role: project.isArchived ? nil : .destructive
                    ) {
                        if project.isArchived {
                            Task { await app.setArchived(project, false) }
                        } else {
                            confirmArchive = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(Text("Project options"))
            }
        }
        .sheet(isPresented: $showManual) {
            ManualSessionSheet(project: project)
                .applyTheme(theme)
        }
        .sheet(isPresented: $showShare) {
            SharePosterSheet(
                theme: theme,
                title: project.title,
                hours: app.totalHours(of: project),
                targetHours: project.targetHours,
                focusLine: posterFocusLine,
                dateText: Format.posterStamp(Date()),
                evidence: app.insightsEvidenceCard(),
                evidenceWindowDays: app.insightsWindowDays
            )
            .applyTheme(theme)
        }
        .sheet(item: $craftReceiptToShare) { receipt in
            SharePosterSheet(
                theme: theme,
                title: receipt.focusTitle,
                hours: receipt.totalHours,
                targetHours: nil,
                focusLine: receipt.latestReflection,
                dateText: Format.posterStamp(app.now),
                craftReceipt: receipt,
                initialTemplate: .craftReceipt
            )
            .applyTheme(theme)
        }
        .sheet(isPresented: $showEdit) {
            EditProjectSheet(project: project)
                .applyTheme(theme)
        }
        .sheet(item: $editingSession) { session in
            EditSessionSheet(session: session)
                .applyTheme(theme)
        }
        .confirmationDialog(
            "Delete this session?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let session = pendingDelete {
                    Task { await app.deleteSession(session) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
        .confirmationDialog(
            "Archive \"\(project.title)\"?",
            isPresented: $confirmArchive,
            titleVisibility: .visible
        ) {
            Button("Archive", role: .destructive) {
                Task { await app.setArchived(project, true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Archived projects stay in your archive and don't count toward the free plan.")
        }
    }

    // MARK: ① 头部：goal / 目标 + 小环（总进度；标题在导航栏展示不重复，环色随 App 主题）

    private var headerSection: some View {
        Section {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    if let goal = project.goal {
                        Text(goal)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                    // 三元里混了插值会被推成 String，Text(String) 不查表 → 拆成两支。
                    if let target = project.targetHours {
                        Text("Target \(Int(target)) h")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Cumulative log")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                ProgressRing(
                    hours: app.totalHours(of: project),
                    targetHours: project.targetHours,
                    accent: theme.accent,
                    indicatorAccent: ProjectAccent.resolved(project.accentKey).dialColor(for: theme),
                    lineWidth: 8,
                    numberFont: .system(size: 20, weight: .semibold),
                    numberSize: 20,
                    showsSubtitle: false
                )
                .frame(width: 92, height: 92)
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: ② 统计行：总 / 本月 / 活跃天数（诚实账本口径，彻底移除反模式 Streak）

    private var statsSection: some View {
        Section {
            // TripleStatsRow 的 label 是 String（StatBlock 内部 Text(value) 直出），
            // 不走自动查表，这里显式取译文。
            TripleStatsRow(values: [
                (Format.naturalDuration(hours: app.totalHours(of: project)), String(localized: "Total")),
                (Format.naturalDuration(hours: monthHours), String(localized: "This month")),
                ("\(app.activeDays(for: project))", String(localized: "Active days")),
            ])
            .padding(.vertical, 6)
        }
    }

    // MARK: ②b 双视图切换：Timeline | Dossier

    private var modeSwitcherSection: some View {
        Section {
            Picker("Project view", selection: $detailMode) {
                Text("Timeline").tag(DetailMode.timeline)
                Text("Dossier").tag(DetailMode.dossier)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("project-detail-mode")
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            .listRowBackground(Color.clear)
        }
    }

    // MARK: ③b 刻意练习档案本（Dossier）

    private var dossierSection: some View {
        let series = app.focusSeries(for: project)
        return Section {
            if series.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No practice focuses yet")
                        .font(.subheadline.weight(.medium))
                    Text("Add a focus when you start or edit a session to group hours and reflections by piece or skill.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            } else {
                ForEach(series) { item in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(item.focus)
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Spacer(minLength: 8)
                            Text(Format.naturalDuration(hours: item.totalHours))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(theme.accentText)
                        }

                        HStack(spacing: 12) {
                            Text("\(item.sessionCount) sessions")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let ratio = item.unbrokenRatio {
                                let pct = "\(Int((ratio * 100).rounded()))%"
                                Text("·")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("\(pct) unbroken")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            Text(Format.dayStamp(item.lastPracticedAt, now: app.now))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        if !item.reflections.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(item.reflections.prefix(4)) { entry in
                                    HStack(alignment: .top, spacing: 8) {
                                        Circle()
                                            .fill(theme.accent.opacity(0.6))
                                            .frame(width: 5, height: 5)
                                            .padding(.top, 5)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(entry.note)
                                                .font(.caption)
                                                .foregroundStyle(.primary.opacity(0.86))
                                            Text(Format.dayStamp(entry.date, now: app.now))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 2)
                        }

                        Button {
                            guard app.isUnlocked else {
                                app.paywallContext = .export
                                return
                            }
                            craftReceiptToShare = CraftReceiptData(
                                projectTitle: project.title,
                                focusTitle: item.focus,
                                totalHours: item.totalHours,
                                sessionCount: item.sessionCount,
                                unbrokenRatio: item.unbrokenRatio,
                                latestReflection: item.latestNote,
                                lastPracticedAt: item.lastPracticedAt
                            )
                        } label: {
                            Label("Share Craft Receipt", systemImage: app.isUnlocked ? "doc.text.image" : "lock.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.accentText)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(theme.accent.opacity(0.10))
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("dossier-share-\(item.focus)")
                    }
                    .padding(.vertical, 6)
                }
            }
        } header: {
            Text("PRACTICE DOSSIER")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: ③ 会话时间线（按天分组，新在前）

    private var timelineSection: some View {
        Section {
            ForEach(dayGroups, id: \.day) { group in
                Section {
                    ForEach(group.sessions) { session in
                        SessionRow(session: session, theme: theme)
                            .contentShape(Rectangle())
                            .onTapGesture { editingSession = session }
                            .accessibilityAddTraits(.isButton)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    pendingDelete = session
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    editingSession = session
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                            }
                    }
                } header: {
                    Text(Format.dayStamp(group.day, now: app.now))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("SESSIONS")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        } footer: {
            if !app.isUnlocked {
                Text("Showing the last \(PlanLimits.free.historyDays ?? 14) days — unlock for full history.")
            }
        }
    }

    private var monthHours: Double {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .month, for: app.now)?.start ?? cal.startOfDay(for: app.now)
        let end = cal.date(byAdding: .month, value: 1, to: start)!
        return Aggregation.hours(from: start, to: end, of: project.id, in: app.sessions, at: app.now)
    }

    private struct DayGroup {
        let day: Date
        let sessions: [PracticeSession]
    }

    private var dayGroups: [DayGroup] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: app.sessions(of: project)) { session in
            cal.startOfDay(for: session.startedAt)
        }
        return grouped
            .map { DayGroup(day: $0.key, sessions: $0.value.sorted { $0.startedAt > $1.startedAt }) }
            .sorted { $0.day > $1.day }
    }
}

/// 补录表单（R2Q3）：起止时间 + 可选焦点 / 备注。
///
/// 三条校验来自 `SessionEditing`，改一个日期就实时重算——不让用户按下「Add」
/// 才知道自己填了未来时间。补录一律不标 Deep Mode（见 AppModel.addManualSession）。
struct ManualSessionSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    let project: Project

    /// 默认：一小时前开始，刚刚结束。多数补录都是「练完才想起来没按开始」。
    @State private var start = Date().addingTimeInterval(-3600)
    @State private var end = Date()
    @State private var focus = ""
    @State private var note = ""
    @State private var serverIssue: SessionEditIssue?

    /// 实时校验：DatePicker 已经限了上限，这层是给「手输了不可能的时间」兜底。
    private var liveIssue: SessionEditIssue? {
        SessionEditing.validate(start: start, end: end, now: Date())
    }

    private var shownIssue: SessionEditIssue? { liveIssue ?? serverIssue }

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Starts", selection: $start, in: ...Date())
                    DatePicker("Ends", selection: $end, in: ...Date())
                    LabeledContent("Duration") {
                        Text(Format.shortDuration(max(0, end.timeIntervalSince(start))))
                            .monospacedDigit()
                    }
                    if let issue = shownIssue {
                        Label(issueText(issue), systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                Section("Focus (optional)") {
                    TextField("What's today's focus?", text: $focus)
                }
                Section("Note (optional)") {
                    TextField("What did you work on?", text: $note, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Add record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task {
                            let issue = await app.addManualSession(
                                project: project,
                                start: start,
                                end: end,
                                note: note,
                                focus: focus
                            )
                            if let issue {
                                serverIssue = issue
                            } else {
                                dismiss()
                            }
                        }
                    }
                    .disabled(shownIssue != nil)
                }
            }
            .onChange(of: start) { _, _ in serverIssue = nil }
            .onChange(of: end) { _, _ in serverIssue = nil }
        }
        .presentationDetents([.medium, .large])
    }

    /// 校验提示：把 `SessionEditIssue` 翻成一句话。上限小时数走插值，闸门会查 `%lld`。
    private func issueText(_ issue: SessionEditIssue) -> LocalizedStringKey {
        switch issue {
        case .endNotAfterStart: return "End must be after start"
        case .endInFuture: return "End can't be in the future"
        case .durationTooLong(let maxHours):
            return "Sessions can be at most \(maxHours) hours"
        }
    }
}

/// 编辑单条历史会话：改起止时间（时长随之重算）或整条删除。
///
/// 为什么单独做而不复用补录表单：这里改的是**已经存在的记录**，
/// 除了起止，还牵涉「删掉它」这个不可撤销动作，得有自己的确认。
struct EditSessionSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    let session: PracticeSession

    @State private var start: Date
    @State private var end: Date
    @State private var focus: String
    @State private var note: String
    @State private var serverIssue: SessionEditIssue?
    @State private var confirmDelete = false

    init(session: PracticeSession) {
        self.session = session
        // 未结束的会话（理论上不该出现在历史里）按累计秒数推出一个 end，避免出现空日期。
        let s = session.startedAt
        let e = session.endedAt ?? s.addingTimeInterval(max(session.accumulatedSeconds, 60))
        _start = State(initialValue: s)
        _end = State(initialValue: e)
        _focus = State(initialValue: session.focus ?? "")
        _note = State(initialValue: session.note ?? "")
    }

    private var liveIssue: SessionEditIssue? {
        SessionEditing.validate(start: start, end: end, now: Date())
    }

    private var shownIssue: SessionEditIssue? { liveIssue ?? serverIssue }

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Starts", selection: $start, in: ...Date())
                    DatePicker("Ends", selection: $end, in: ...Date())
                    LabeledContent("Duration") {
                        Text(Format.shortDuration(max(0, end.timeIntervalSince(start))))
                            .monospacedDigit()
                    }
                    if let issue = shownIssue {
                        Label(issueText(issue), systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                Section("Session focus") {
                    TextField("What's today's focus?", text: $focus)
                        .accessibilityIdentifier("edit-session-focus")
                }
                Section("Note") {
                    TextEditor(text: $note)
                        .frame(minHeight: 84)
                        .accessibilityIdentifier("edit-session-note")
                }
                Section {
                    Button("Delete session", role: .destructive) { confirmDelete = true }
                } footer: {
                    Text("Editing a record only changes this entry. Nothing else is touched.")
                }
            }
            .navigationTitle("Edit record")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            let issue = await app.editSession(
                                session,
                                start: start,
                                end: end,
                                focus: focus,
                                note: note,
                                updateTextFields: true
                            )
                            if let issue {
                                serverIssue = issue
                            } else {
                                dismiss()
                            }
                        }
                    }
                    .disabled(shownIssue != nil)
                }
            }
            .onChange(of: start) { _, _ in serverIssue = nil }
            .onChange(of: end) { _, _ in serverIssue = nil }
            .confirmationDialog(
                "Delete this session?",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    Task {
                        await app.deleteSession(session)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func issueText(_ issue: SessionEditIssue) -> LocalizedStringKey {
        switch issue {
        case .endNotAfterStart: return "End must be after start"
        case .endInFuture: return "End can't be in the future"
        case .durationTooLong(let maxHours):
            return "Sessions can be at most \(maxHours) hours"
        }
    }
}

/// 编辑项目（改名 / 改目标 / 改强调色）。
struct EditProjectSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    let project: Project

    @State private var title = ""
    @State private var goal = ""
    @State private var targetText = ""
    @State private var accentKey = "sage"

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Project name", text: $title)
                }
                Section("Goal (optional)") {
                    TextField("Your why — shown on Home", text: $goal, axis: .vertical)
                        .lineLimit(2...3)
                }
                Section("Target hours (optional)") {
                    TextField("e.g. 100", text: $targetText)
                        .keyboardType(.decimalPad)
                }
                Section("Accent") {
                    HStack(spacing: 14) {
                        ForEach(ProjectAccent.allCases, id: \.self) { accent in
                            Button {
                                accentKey = accent.rawValue
                            } label: {
                            Circle()
                                .fill(accent.color)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle().stroke(
                                        accentKey == accent.rawValue
                                            ? Color.accentColor : .clear,
                                        lineWidth: 2.5
                                    )
                                )
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Edit project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            var updated = project
                            updated.title = title
                            updated.goal = goal.isEmpty ? nil : goal
                            updated.targetHours = Double(targetText)
                            updated.accentKey = accentKey
                            await app.updateProject(updated)
                            dismiss()
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                title = project.title
                goal = project.goal ?? ""
                targetText = project.targetHours.map { "\(Int($0))" } ?? ""
                accentKey = project.accentKey
            }
        }
        .presentationDetents([.medium, .large])
    }
}
