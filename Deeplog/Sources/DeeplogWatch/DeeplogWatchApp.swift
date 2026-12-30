import SwiftUI
import WatchKit
import DeeplogCore
import DeeplogUI

@main
struct DeeplogWatchApp: App {
    @State private var store = WatchStore()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .task {
                    store.activateBridge()
                }
        }
    }
}

/// 根视图：速记页覆盖一切；否则纵向 3 页（表盘/计时、台账、项目）。
struct WatchRootView: View {
    @Environment(WatchStore.self) private var store
    @State private var tab: Int = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if store.isShowingEndNote, let ended = store.justEnded {
                WatchEndSessionView(ended: ended)
            } else {
                TabView(selection: $tab) {
                    WatchHomeTabView()
                        .tag(0)
                    WatchLedgerView()
                        .tag(1)
                    WatchProjectsView(onSelect: { tab = 0 })
                        .tag(2)
                }
                .tabViewStyle(.verticalPage)
            }
        }
    }
}

struct WatchHomeTabView: View {
    @Environment(WatchStore.self) private var store

    var body: some View {
        if store.activeSession != nil {
            WatchChronometerView()
        } else {
            WatchDialHomeView()
        }
    }
}

// MARK: - Shared chrome

enum WatchPalette {
    static let background = Color.black
    static let card = Color(red: 0.086, green: 0.094, blue: 0.102) // #16181A
    static let ink = Color.white
    static let secondary = Color.white.opacity(0.62)
}

extension WatchStore {
    var accentColor: Color {
        ProjectAccent.resolved(selectedProject?.accentId ?? "glacier").color
    }
}

/// 60 刻度天文台盘（可复用：主屏表盘 / Deep Mode 定圈）。
struct WatchDialFace: View {
    let accent: Color
    let progress: Double
    var highlightFraction: Double? = nil
    var showSeconds: Bool = true

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2 - 2
            let inner = outer * 0.78

            // 轨道
            let track = Path(ellipseIn: CGRect(x: center.x - outer, y: center.y - outer, width: outer * 2, height: outer * 2))
            context.stroke(track, with: .color(Color.white.opacity(0.10)), lineWidth: 1)

            // 60 刻度：每 5 格一根长刻度
            if showSeconds || highlightFraction != nil {
                for tick in 0..<60 {
                    let angle = -Double.pi / 2 + (2.0 * Double.pi / 60.0) * Double(tick)
                    let major = tick % 5 == 0
                    let from = inner - (major ? 4 : 2)
                    var path = Path()
                    path.move(to: CGPoint(x: center.x + cos(angle) * from, y: center.y + sin(angle) * from))
                    path.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                    let opacity: Double
                    if let highlight = highlightFraction {
                        opacity = Double(tick) / 60.0 <= highlight ? 0.95 : 0.16
                    } else {
                        opacity = major ? 0.55 : 0.22
                    }
                    context.stroke(path, with: .color(major || highlightFraction != nil ? accent.opacity(opacity) : Color.white.opacity(opacity)), lineWidth: major ? 1.6 : 0.8)
                }
            }

            // 进度弧
            if !showSeconds {
                let radius = inner - 7
                var arc = Path()
                arc.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * max(0.001, min(1, progress))), clockwise: false)
                context.stroke(arc, with: .color(accent.opacity(0.85)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
    }
}

// MARK: - Screen 1 · Dial Home

struct WatchDialHomeView: View {
    @Environment(WatchStore.self) private var store
    @State private var crownValue: Double = 0
    @State private var showBezel = false

    private var project: WatchSyncProjectDTO? { store.selectedProject }
    private var accent: Color { store.accentColor }

    var body: some View {
        NavigationStack {
            Group {
                if store.activeProjects.isEmpty {
                    VStack(spacing: 8) {
                        Text("Deeplog")
                            .font(.headline)
                        Text("No practice project yet. Create one in Deeplog first.")
                            .font(.footnote)
                            .foregroundStyle(WatchPalette.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    dialContent
                }
            }
            .navigationDestination(isPresented: $showBezel) {
                WatchBezelSetupView()
            }
        }
        .onAppear { syncCrown() }
        .onChange(of: store.selectedProjectIndex) { _, _ in syncCrown() }
        .onChange(of: crownValue) { _, newValue in
            let target = Int(newValue.rounded())
            let current = store.selectedProjectIndex
            if target != current {
                store.crownSelect(offset: target - current)
                WKInterfaceDevice.current().play(.click)
            }
        }
    }

    private func syncCrown() {
        crownValue = Double(store.selectedProjectIndex)
    }

    private var dialContent: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let today = store.todaySeconds(at: context.date)
            let progress = min(1, today / (8 * 3600))
            ScrollView {
                VStack(spacing: 6) {
                    ZStack {
                        WatchDialFace(accent: accent, progress: progress)
                            .frame(width: 112, height: 112)
                        VStack(spacing: 1) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 6, height: 6)
                                Text(project?.name ?? "")
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                            }
                            Text(Format.shortDuration(today))
                                .font(.system(size: 24, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text("Today")
                                .font(.system(size: 10))
                                .foregroundStyle(WatchPalette.secondary)
                        }
                    }
                    .padding(.top, 2)

                    HStack(spacing: 6) {
                        Button {
                            store.startOpen()
                            WKInterfaceDevice.current().play(.start)
                        } label: {
                            Label("Start", systemImage: "play.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)

                        Button {
                            showBezel = true
                        } label: {
                            Text("Deep")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .buttonStyle(.bordered)
                        .tint(accent)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .focusable(true)
        .digitalCrownRotation(
            $crownValue,
            from: 0,
            through: Double(max(0, store.activeProjects.count - 1)),
            by: 1,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: false
        )
    }
}

// MARK: - Screen 2a · Bezel Setup

struct WatchBezelSetupView: View {
    @Environment(WatchStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Double = 25

    private var accent: Color { store.accentColor }

    private var snapped: Int {
        let clamped = min(180, max(15, minutes))
        return Int((clamped / 5).rounded()) * 5
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(store.selectedProject?.name ?? "")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WatchPalette.secondary)

                ZStack {
                    WatchDialFace(
                        accent: accent,
                        progress: 0,
                        highlightFraction: Double(snapped - 15) / Double(180 - 15)
                    )
                    .frame(width: 104, height: 104)

                    VStack(spacing: 1) {
                        Text("\(snapped) min")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("Deep Mode")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(WatchPalette.secondary)
                    }
                }

                Text("One commitment. No pause.")
                    .font(.system(size: 10))
                    .foregroundStyle(WatchPalette.secondary)

                Button {
                    store.startDeep(minutes: snapped)
                    WKInterfaceDevice.current().play(.start)
                    dismiss()
                } label: {
                    Text("Start Deep Mode")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .padding(.top, 2)
            }
            .padding(.horizontal, 4)
        }
        .onAppear {
            minutes = Double(store.lastDeepMinutes)
        }
        .focusable(true)
        .digitalCrownRotation(
            $minutes,
            from: 15,
            through: 180,
            by: 5,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .navigationTitle("Deep Mode")
    }
}

// MARK: - Screen 2b · Chronometer

struct WatchChronometerView: View {
    @Environment(WatchStore.self) private var store
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var confirmEnd = false

    private var active: WatchSyncSessionDTO? { store.activeSession }
    private var accent: Color {
        guard let active,
              let project = store.activeProjects.first(where: { $0.id == active.projectId }) else {
            return store.accentColor
        }
        return ProjectAccent.resolved(project.accentId).color
    }
    private var projectName: String {
        guard let active else { return "" }
        return store.activeProjects.first(where: { $0.id == active.projectId })?.name ?? ""
    }

    var body: some View {
        if let active {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(active: active, now: context.date)
            }
            .task(id: active.id) {
                await runDeepDeadlineTask(for: active)
            }
        }
    }

    @ViewBuilder
    private func content(active: WatchSyncSessionDTO, now: Date) -> some View {
        let paused = active.pausedAt != nil
        let elapsed = store.elapsed(of: active, at: now)
        let deadline = store.deepDeadline(of: active)
        let progress: Double = {
            if let target = active.targetDuration, target > 0 {
                return min(1, elapsed / target)
            }
            return min(1, elapsed / 3600)
        }()
        let ringAccent = accent

        ScrollView {
            VStack(spacing: 5) {
                ZStack {
                    if !isLuminanceReduced {
                        WatchDialFace(accent: ringAccent, progress: 0)
                            .frame(width: 104, height: 104)
                            .opacity(0.45)
                    }
                    Circle()
                        .trim(from: 0, to: max(0.002, progress))
                        .stroke(ringAccent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: isLuminanceReduced ? 96 : 82, height: isLuminanceReduced ? 96 : 82)
                        .opacity(isLuminanceReduced ? 0.45 : 1)

                    VStack(spacing: 1) {
                        if isLuminanceReduced {
                            Text(Format.shortDuration(elapsed))
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        } else if active.isDeepMode, let deadline {
                            Text(timerInterval: min(now, deadline)...max(now, deadline), countsDown: true)
                                .font(.system(size: 26, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        } else if paused {
                            Text(Format.clock(elapsed))
                                .font(.system(size: 26, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        } else {
                            let start = active.startedAt.addingTimeInterval(active.pausedDuration)
                            Text(timerInterval: start...Date.distantFuture, countsDown: false)
                                .font(.system(size: 26, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        }

                        Text(paused ? String(localized: "Paused") : (active.isDeepMode ? String(localized: "Deep Mode") : projectName))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(WatchPalette.secondary)
                            .lineLimit(1)
                    }
                    .opacity(isLuminanceReduced ? 0.75 : 1)
                }
                .opacity(isLuminanceReduced ? 0.45 : 1)

                if isLuminanceReduced {
                    Text(projectName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WatchPalette.secondary)
                        .lineLimit(1)
                } else {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(accent)
                            .frame(width: 6, height: 6)
                        Text(projectName)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                        if active.isDeepMode {
                            Text("Unbroken focus")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(WatchPalette.secondary)
                                .lineLimit(1)
                        }
                    }

                    if !active.isDeepMode {
                        HStack(spacing: 6) {
                            Button {
                                if paused {
                                    store.resume()
                                    WKInterfaceDevice.current().play(.start)
                                } else {
                                    store.pause()
                                    WKInterfaceDevice.current().play(.stop)
                                }
                            } label: {
                                Text(paused ? "Resume" : "Pause")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 38)
                            }
                            .buttonStyle(.bordered)
                            .tint(accent)

                            Button {
                                store.endActive()
                                WKInterfaceDevice.current().play(.click)
                            } label: {
                                Text("End session")
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 38)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(accent)
                        }
                    } else {
                        Button {
                            confirmEnd = true
                        } label: {
                            Text("End early")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 40)
                        }
                        .buttonStyle(.bordered)
                        .tint(accent)
                        .confirmationDialog("End early", isPresented: $confirmEnd, titleVisibility: .visible) {
                            Button("End early", role: .destructive) {
                                store.endActive()
                            }
                            Button("Keep timing", role: .cancel) {}
                        } message: {
                            Text("End the running practice session and save it to your log.")
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func runDeepDeadlineTask(for active: WatchSyncSessionDTO) async {
        let deadline: Date? = await MainActor.run {
            store.deepDeadline(of: active)
        }
        guard let deadline else { return }
        let delay = deadline.timeIntervalSinceNow
        if delay > 0 {
            try? await Task.sleep(for: .seconds(delay))
        }
        guard !Task.isCancelled else { return }
        await MainActor.run {
            guard store.activeSession?.id == active.id else { return }
            WatchHaptic.repeater()
            store.finishDeepAtDeadline()
        }
    }
}

enum WatchHaptic {
    @MainActor
    static func repeater() {
        Task { @MainActor in
            WKInterfaceDevice.current().play(.notification)
            try? await Task.sleep(for: .milliseconds(180))
            WKInterfaceDevice.current().play(.click)
            try? await Task.sleep(for: .milliseconds(180))
            WKInterfaceDevice.current().play(.success)
        }
    }
}

// MARK: - End note

struct WatchEndSessionView: View {
    @Environment(WatchStore.self) private var store
    let ended: WatchSyncSessionDTO

    private var projectName: String {
        store.activeProjects.first(where: { $0.id == ended.projectId })?.name
            ?? store.projects.first(where: { $0.id == ended.projectId })?.name
            ?? ""
    }

    var body: some View {
        @Bindable var bindableStore = store
        let elapsed = store.elapsed(of: ended, at: Date())
        let accent = ProjectAccent.resolved(
            store.projects.first(where: { $0.id == ended.projectId })?.accentId ?? "glacier"
        ).color

        ScrollView {
            VStack(spacing: 5) {
                Text(projectName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WatchPalette.secondary)
                    .lineLimit(1)
                Text(Format.shortDuration(elapsed))
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("Saved to your record")
                    .font(.system(size: 10))
                    .foregroundStyle(WatchPalette.secondary)

                TextField("Add focus note", text: $bindableStore.endNoteDraft)
                    .font(.system(size: 13))
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(WatchPalette.card, in: RoundedRectangle(cornerRadius: 10))
                    .padding(.top, 2)

                Button {
                    store.saveEndNote()
                } label: {
                    Text("Save")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
            }
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Screen 3 · Wrist Ledger

struct WatchLedgerView: View {
    @Environment(WatchStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let accent = store.accentColor
            let today = store.todaySeconds(at: now)
            let week = store.weekSeconds(at: now)
            let bars = store.lastSevenDaysSeconds(at: now)
            let peak = max(bars.max() ?? 0, 1)

            ScrollView {
                VStack(spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Today")
                                .font(.system(size: 10))
                                .foregroundStyle(WatchPalette.secondary)
                            Text(Format.shortDuration(today))
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 4)
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("This week")
                                .font(.system(size: 10))
                                .foregroundStyle(WatchPalette.secondary)
                            Text(Format.shortDuration(week))
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .padding(.top, 2)

                    HStack(alignment: .bottom, spacing: 5) {
                        ForEach(Array(bars.enumerated()), id: \.offset) { index, seconds in
                            Capsule()
                                .fill(index == bars.count - 1 ? accent : accent.opacity(0.55))
                                .frame(width: 7, height: max(4, 42 * CGFloat(seconds / peak)))
                        }
                    }
                    .frame(height: 46, alignment: .bottom)
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 3) {
                        AnnualRingCanvas(days: store.ringDays(at: now), accent: accent, lineWidth: 1.4)
                            .frame(width: 78, height: 78)
                        if !store.isProUnlocked {
                            Text("Full year in Pro on iPhone")
                                .font(.system(size: 10))
                                .foregroundStyle(WatchPalette.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }
}

// MARK: - Screen 4 · Projects & Sync

struct WatchProjectsView: View {
    @Environment(WatchStore.self) private var store
    let onSelect: () -> Void

    var body: some View {
        let projects = store.activeProjects
        let now = Date()

        ScrollView {
            VStack(spacing: 6) {
                if projects.isEmpty {
                    Text("No practice project yet. Create one in Deeplog first.")
                        .font(.footnote)
                        .foregroundStyle(WatchPalette.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)
                } else {
                    ForEach(projects, id: \.id) { project in
                        let accent = ProjectAccent.resolved(project.accentId).color
                        Button {
                            store.select(projectId: project.id)
                            WKInterfaceDevice.current().play(.click)
                            onSelect()
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 8, height: 8)
                                Text(project.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Text(Format.shortDuration(store.projectTotalSeconds(projectId: project.id, at: now)))
                                    .font(.system(size: 11))
                                    .foregroundStyle(WatchPalette.secondary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .background(
                                store.selectedProjectId == project.id ? WatchPalette.card : Color.white.opacity(0.04),
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                syncPill
                    .padding(.top, 2)
            }
            .padding(.horizontal, 4)
        }
    }

    private var syncPill: some View {
        let pending = store.pendingCount
        let text: String = {
            if pending > 0 {
                return String(localized: "Pending · \(pending) sessions")
            }
            if let generated = store.snapshotGeneratedAt {
                let relative = RelativeDateTimeFormatter().localizedString(for: generated, relativeTo: Date())
                return String(localized: "Synced · \(relative)")
            }
            return String(localized: "Open Deeplog to start")
        }()
        return Text(text)
            .font(.system(size: 10))
            .foregroundStyle(WatchPalette.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}
