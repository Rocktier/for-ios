import SwiftUI
import UIKit
import UniformTypeIdentifiers
import DeeplogUI

/// Settings（R2Q4 七项）：Appearance / iCloud 状态 / Export CSV / Restore /
/// Deep Mode & Guided Access 说明 / Privacy Policy / Version。
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(StoreManager.self) private var store
    @Environment(ThemeController.self) private var themeController
    @Environment(\.theme) private var theme

    // 状态文案是 String（赋给 @State 再 Text(...) 展示），SwiftUI 不会自动查表，
    // 一律在赋值处取译文。
    @State private var iCloudStatus = String(localized: "Checking…")
    @State private var showGuidedAccess = false
    @State private var csvURL: URL?
    @State private var restoreError: String?
    @State private var backupURL: URL?
    @State private var showImporter = false
    @State private var importMessage: String?
    @State private var importURL: URL?
    @State private var importKind: ImportKind = .backup
    @AppStorage(AmbientSoundEngine.DefaultsKey.completionChime) private var completionChime = false

    /// 同一个 fileImporter 服务两种导入，靠这个区分，免得挂两个 importer 抢弹窗。
    private enum ImportKind {
        case backup
        case csv
    }

    private let privacyURL = URL(string: "https://rocktier.com/privacy/deeplog")!

    var body: some View {
        Form {
            appearanceSection
            dataSection
            purchaseSection
            soundSection
            aboutSection
            RocktierFamilyCard()
        }
        .scrollContentBackground(.hidden)
        .background(theme.background)
        .navigationTitle("Settings")
        .task { await checkiCloud() }
        .sheet(isPresented: $showGuidedAccess) {
            GuidedAccessSheet()
                .applyTheme(theme)
        }
        .sheet(isPresented: .init(
            get: { csvURL != nil },
            set: { if !$0 { csvURL = nil } }
        )) {
            if let csvURL {
                ActivityShareSheet(items: [csvURL])
                    .ignoresSafeArea()
                    .applyTheme(theme)
            }
        }
        .sheet(isPresented: .init(
            get: { backupURL != nil },
            set: { if !$0 { backupURL = nil } }
        )) {
            if let backupURL {
                ActivityShareSheet(items: [backupURL])
                    .ignoresSafeArea()
                    .applyTheme(theme)
            }
        }
        // 选中文件后只记 URL，真正的读盘与合并在 .task(id:) 里做：
        // fileImporter 的 completion 不保证主线程上下文，@State 与 @Observable 都该在主线程改。
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json, .commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                importURL = urls.first
            case .failure(let error):
                importMessage = String(localized: "Could not read the file: \(error.localizedDescription)")
            }
        }
        .task(id: importURL) {
            guard let url = importURL else { return }
            importURL = nil
            switch importKind {
            case .backup:
                await importBackup(at: url)
            case .csv:
                await importCSV(at: url)
            }
        }
        .alert("Backup", isPresented: .init(
            get: { importMessage != nil },
            set: { if !$0 { importMessage = nil } }
        )) {
            Button("OK", role: .cancel) { importMessage = nil }
        } message: {
            Text(importMessage ?? "")
        }
        .alert("Restore failed", isPresented: .init(
            get: { restoreError != nil },
            set: { if !$0 { restoreError = nil } }
        )) {
            Button("OK", role: .cancel) { restoreError = nil }
        } message: {
            Text(restoreError ?? "")
        }
    }

    // MARK: ① Appearance（主题网格 + 跟随系统）

    private var appearanceSection: some View {
        Section {
            ThemePickerGrid(current: theme) { selected in
                // 主题切换必须一步到位（Card 4）。
                // 走默认动画的话，底色与文字色会在两套主题之间**插值**：
                // 中间那几帧既不是旧主题也不是新主题，浅深切换时看起来就是闪了一下。
                // 关掉这一笔动画，等于让系统一次重绘到位。
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    themeController.select(selected)
                }
                app.refreshWatchSnapshot()
            }
            Toggle(isOn: .init(
                get: { themeController.followSystem },
                set: { newValue in
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        themeController.setFollowSystem(newValue)
                    }
                    app.refreshWatchSnapshot()
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Follow System Appearance")
                    Text("Light & dark switch with your iPhone")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            #if os(iOS)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack {
                    Text("Language")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "en") ?? "English")
                        .foregroundStyle(.secondary)
                    Image(systemName: "arrow.up.forward")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            #endif
        } header: {
            Text("Appearance")
        }
    }

    // MARK: ② Data：iCloud 状态 + CSV 导出

    private var dataSection: some View {
        Section {
            HStack {
                Text("iCloud Sync")
                Spacer()
                Text(iCloudStatus)
                    .foregroundStyle(.secondary)
            }
            Button {
                exportCSV()
            } label: {
                HStack {
                    Text("Export CSV")
                    Spacer()
                    if !app.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(app.isUnlocked && app.sessions.isEmpty)

            // 全量备份：项目 + 会话一个文件。恢复只补缺失，不覆盖本地账本。
            Button {
                exportBackup()
            } label: {
                HStack {
                    Text("Export backup (JSON)")
                    Spacer()
                    if !app.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Button {
                guard app.isUnlocked else {
                    app.paywallContext = .export
                    return
                }
                importKind = .backup
                showImporter = true
            } label: {
                HStack {
                    Text("Restore from backup…")
                    Spacer()
                    if !app.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Button {
                guard app.isUnlocked else {
                    app.paywallContext = .export
                    return
                }
                importKind = .csv
                showImporter = true
            } label: {
                HStack {
                    Text("Import CSV…")
                    Spacer()
                    if !app.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Data")
        } footer: {
            if !app.isUnlocked {
                Text("CSV export and backups are part of Deeplog Pro.")
            } else if app.sessions.isEmpty {
                Text("No sessions to export yet.")
            } else {
                Text("A backup is one JSON file with every project and session. Restoring only adds what's missing — it never overwrites your log. CSV import accepts Toggl exports or Date / Project / Duration columns.")
            }
        }
    }

    // MARK: ③ Purchases：恢复购买

    // MARK: ④ Sound：到点提示音（默认关闭）

    private var ambient: AmbientSoundEngine { AmbientSoundEngine.shared }

    private var binauralBinding: Binding<Bool> {
        Binding(
            get: { ambient.binauralEnabled },
            set: { newValue in
                guard app.isUnlocked else {
                    if newValue { app.paywallContext = .soundscape }
                    return
                }
                ambient.setBinauralEnabled(newValue)
            }
        )
    }

    private var soundSection: some View {
        Section {
            Toggle("Completion chime", isOn: $completionChime)
            Toggle(isOn: binauralBinding) {
                HStack(spacing: 6) {
                    Text("10 Hz binaural beat")
                    if !app.isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Sound")
        } footer: {
            Text("Ambient soundscapes run on the lock screen and mix with your music. The 10 Hz binaural beat needs headphones. One quiet chime marks the end of a Deep Mode session; off by default.")
        }
    }

    private var purchaseSection: some View {
        Section {
            Button {
                Task {
                    do {
                        try await store.restore()
                    } catch {
                        restoreError = error.localizedDescription
                    }
                }
            } label: {
                Text("Restore Purchases")
            }
        } header: {
            Text("Purchases")
        }
    }

    // MARK: ④ About：Guided Access / 隐私 / 版本

    private var aboutSection: some View {
        Section {
            Button {
                showGuidedAccess = true
            } label: {
                HStack {
                    Text("Deep Mode & Guided Access")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Link(destination: privacyURL) {
                HStack {
                    Text("Privacy Policy")
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Text("Version")
                Spacer()
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("About")
        }
    }

    // MARK: - Actions

    private func checkiCloud() async {
        do {
            let status = try await CKContainer.default().accountStatus()
            switch status {
            case .available: iCloudStatus = String(localized: "On")
            case .noAccount: iCloudStatus = String(localized: "Not signed in")
            default: iCloudStatus = String(localized: "Unavailable")
            }
        } catch {
            iCloudStatus = String(localized: "Unavailable")
        }
    }

    /// 导出全量备份到临时文件（付费墙判断与 CSV 一致）。
    private func exportBackup() {
        guard app.isUnlocked else {
            app.paywallContext = .export
            return
        }
        do {
            let data = try app.exportBackup()
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Deeplog-Backup-\(Int(Date().timeIntervalSince1970)).json")
            try data.write(to: url, options: .atomic)
            backupURL = url
        } catch {
            app.reportError(String(localized: "Export failed: \(error.localizedDescription)"))
        }
    }

    /// 读用户选中的备份文件并合并。安全作用域访问只在读文件期间持有。
    @MainActor
    private func importBackup(at url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            importMessage = String(localized: "Could not read the file: \(error.localizedDescription)")
            return
        }
        do {
            let plan = try await app.restoreBackup(from: data)
            if plan.isEmpty {
                importMessage = String(localized: "Nothing new in this backup — your log already has it all.")
            } else {
                let skipped = plan.skippedProjects + plan.skippedSessions
                // 两句整句而不是拼半句：中文的「跳过 N 条」要整句重排，
                // 拼接出的 " Skipped N that already existed." 无法翻译。
                if skipped > 0 {
                    importMessage = String(localized: "Added \(plan.projectsToAdd.count) projects and \(plan.sessionsToAdd.count) sessions. Skipped \(skipped) that already existed.")
                } else {
                    importMessage = String(localized: "Added \(plan.projectsToAdd.count) projects and \(plan.sessionsToAdd.count) sessions.")
                }
            }
        } catch {
            importMessage = String(localized: "Restore failed: \(error.localizedDescription)")
        }
    }

    /// 读第三方 CSV 并导入。读不出的行只报数量，不编数据。
    @MainActor
    private func importCSV(at url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let text: String
        do {
            text = try String(contentsOf: url, encoding: .utf8)
        } catch {
            importMessage = String(localized: "Could not read the file: \(error.localizedDescription)")
            return
        }
        do {
            let result = try await app.importCSV(text)
            if result.isEmpty {
                importMessage = result.skippedRows == 0
                    ? String(localized: "No sessions found in this file.")
                    : String(localized: "No readable rows. Skipped \(result.skippedRows) rows with unreadable dates or durations.")
            } else {
                // 同备份导入：跳过行单独出一句整句，不拼半句
                if result.skippedRows > 0 {
                    importMessage = String(localized: "Imported \(result.rows.count) sessions. Skipped \(result.skippedRows) unreadable rows.")
                } else {
                    importMessage = String(localized: "Imported \(result.rows.count) sessions.")
                }
            }
        } catch {
            importMessage = String(localized: "Import failed: \(error.localizedDescription)")
        }
    }

    /// 导出 CSV 到临时文件（免费版 → 付费墙语境 .export）。
    private func exportCSV() {
        guard app.isUnlocked else {
            app.paywallContext = .export
            return
        }
        let csv = app.exportCSV()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Deeplog-\(Date().timeIntervalSince1970).csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            csvURL = url
        } catch {
            app.reportError(String(localized: "Export failed: \(error.localizedDescription)"))
        }
    }
}

import CloudKit

/// 矩阵互推卡：纯离线静态链接，无账号、无追踪。
private struct RocktierFamilyCard: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Section {
            row(
                title: String(localized: "md4ai"),
                subtitle: String(localized: "Private on-device redaction before you paste into AI"),
                id: "6852696109",
                identifier: "settings.family.md4ai"
            )
            row(
                title: String(localized: "Longown"),
                subtitle: String(localized: "Track what you own and what it's worth"),
                id: "6844368558",
                identifier: "settings.family.longown"
            )
            row(
                title: String(localized: "Bone & Ink"),
                subtitle: String(localized: "Chinese etymology and calligraphy studio"),
                id: "6847166748",
                identifier: "settings.family.boneandink"
            )
        } header: {
            Text("More from Rocktier")
        } footer: {
            Text("Indie apps, no accounts, no subscriptions, no tracking.")
        }
    }

    private func row(title: String, subtitle: String, id: String, identifier: String) -> some View {
        Link(destination: URL(string: "https://apps.apple.com/app/id\(id)")!) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "arrow.up.forward.app")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accentText)
            }
            .contentShape(Rectangle())
        }
        .listRowBackground(rowBackground)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var rowBackground: some View {
        if theme.appearance == .dark {
            theme.background.overlay(theme.foreground.opacity(0.05))
        } else {
            Color.white.opacity(0.78)
        }
    }
}

/// 直接唤起系统分享面板，避免在 sheet 里套一层孤立的 ShareLink。
private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Guided Access 说明（真锁机的诚实方案，R2Q4）。
struct GuidedAccessSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("True lock-in on iOS")
                        .font(.headline.weight(.semibold))
                    Text("""
                    iOS doesn't allow apps to lock the device, so Deep Mode is honest: \
                    leaving the app marks the session interrupted — no punishment.
                    """)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    Text("For a true lock-in, use the system's Guided Access:")
                        .font(.subheadline.weight(.medium))
                    VStack(alignment: .leading, spacing: 10) {
                        step("1", "Open Settings → Accessibility → Guided Access and turn it on.")
                        step("2", "Set a passcode so only you can end the session.")
                        step("3", "Triple-click the side button inside Deep Mode to lock the device in.")
                        step("4", "Triple-click again (with your passcode) to exit when done.")
                    }
                    Text("Guided Access + Deep Mode turns your iPhone into a single-purpose practice device.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .navigationTitle("Guided Access")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // 步骤正文收 LocalizedStringKey（Text(String) 不查表）；序号是数字不是文案，保持 String。
    private func step(_ number: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.weight(.bold))
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.accentColor.opacity(0.15)))
            Text(text)
                .font(.subheadline)
        }
    }
}
