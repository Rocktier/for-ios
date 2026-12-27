import SwiftUI
import UniformTypeIdentifiers
import All2MDCore
import All2MDData

struct PadWorkbenchView: View {
    @Bindable var model: MDAppModel
    var onScanPaper: (() -> Void)?
    @Environment(\.mdTheme) private var theme
    @State private var searchText = ""
    @State private var formatFilter: String?
    @State private var padMode: ReaderViewMode = .split
    @State private var showOutline = false
    @State private var showExporter = false
    @State private var showPack = false
    @State private var showImporter = false

    private var filteredEntries: [ConversionHistoryEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return model.history.filter { entry in
            let formatOK = formatFilter == nil || MDFormat.tag(for: entry.sourceFormat) == formatFilter
            let searchOK = query.isEmpty || entry.sourceName.localizedCaseInsensitiveContains(query)
            return formatOK && searchOK
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 270, ideal: 310, max: 350)
        } content: {
            // 解除 max: 620 死锁，让 13" iPad 横屏 Split 双栏自然伸展
            middleColumn
                .navigationSplitViewColumnWidth(min: 420, ideal: 680)
        } detail: {
            detailColumn
                .navigationSplitViewColumnWidth(min: 310, ideal: 350, max: 420)
        }
        .navigationSplitViewStyle(.balanced)
        .onDrop(of: [UTType.fileURL], isTargeted: nil) { providers in
            handleDrop(providers: providers)
        }
        .mdFileImporter(
            isPresented: $showImporter,
            onPickedMultiple: { model.convertFiles(at: $0) },
            onFailed: { model.pickerFailed($0) }
        )
        .sheet(isPresented: $showPack) {
            NavigationStack {
                PackForAIView(model: model)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L10n.t("Close")) {
                                showPack = false
                            }
                            .accessibilityIdentifier("pack.close")
                        }
                    }
                    .applyTheme(theme)
            }
            .applyTheme(theme)
        }
        .alert(
            L10n.t("Couldn’t finish"),
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button(L10n.t("OK"), role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let valid = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !valid.isEmpty else { return false }
        Task { @MainActor in
            var urls: [URL] = []
            for provider in valid {
                if let url = await Self.loadDroppedURL(from: provider) {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                model.convertFiles(at: urls)
            }
        }
        return true
    }

    private static func loadDroppedURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data, let str = String(data: data, encoding: .utf8), let url = URL(string: str) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("md4ai")
                        .font(.system(size: 24, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.ink)
                    Text(L10n.t("Offline prep for AI"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondary)
                }
                Spacer(minLength: 8)
                MDIconButton(
                    systemImage: "gearshape",
                    label: L10n.t("Settings"),
                    identifier: "pad.settings"
                ) {
                    model.openSettings()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            searchField
                .padding(.horizontal, 16)

            formatFilterRow

            fileList

            sidebarFooter
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.background.ignoresSafeArea())
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.tertiary)
            TextField(L10n.t("Search files"), text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(theme.ink)
                .accessibilityIdentifier("pad.search")
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.tertiary)
                        .frame(width: 32, height: 44)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(L10n.t("Clear search"))
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(theme.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(theme.hairline, lineWidth: 1)
        )
    }

    private var formatFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                filterChip(title: L10n.t("All"), tag: nil)
                ForEach(allFormatTags, id: \.self) { tag in
                    filterChip(title: tag, tag: tag)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var allFormatTags: [String] {
        var tags = MDFormat.badgeOrder
        if model.history.contains(where: { MDFormat.tag(for: $0.sourceFormat) == "OCR" }) && !tags.contains("OCR") {
            tags.append("OCR")
        }
        return tags
    }

    private func filterChip(title: String, tag: String?) -> some View {
        let selected = formatFilter == tag
        return Button {
            formatFilter = tag
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(selected ? theme.accentText : theme.secondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? theme.accent : theme.sunken)
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("pad.filter.\(tag ?? "all")")
    }

    private var fileList: some View {
        let entries = filteredEntries
        return ScrollView {
            VStack(spacing: 6) {
                if entries.isEmpty {
                    MDEmptyState(
                        systemImage: model.history.isEmpty ? "tray" : "doc.text.magnifyingglass",
                        title: model.history.isEmpty ? L10n.t("No conversions yet") : L10n.t("No matching files"),
                        message: model.history.isEmpty
                            ? L10n.t("Convert a file or scan paper to start.")
                            : L10n.t("Try another search or format filter.")
                    )
                } else {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        Button {
                            model.selectHistoryEntry(entry)
                        } label: {
                            PadFileRow(entry: entry, isSelected: model.activeRecord?.id == entry.id)
                        }
                        .buttonStyle(PressScaleButtonStyle(scale: 0.99))
                        .contextMenu {
                            Button(role: .destructive) {
                                model.removeHistoryEntry(entry.id)
                            } label: {
                                Label(L10n.t("Delete"), systemImage: "trash")
                            }
                        }
                        .accessibilityIdentifier("pad.file.\(index)")
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var sidebarFooter: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.accent)
                Text(L10n.t("100% offline · No account · No tracking"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(theme.elevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(theme.hairline, lineWidth: 1)
            )

            HStack(spacing: 8) {
                MDPrimaryButton(
                    title: L10n.t("Convert"),
                    systemImage: "arrow.up.doc",
                    isEnabled: !model.isConverting,
                    identifier: "pad.convertFile"
                ) {
                    showImporter = true
                }
                MDSecondaryButton(
                    title: L10n.t("Scan"),
                    systemImage: "camera.viewfinder",
                    isEnabled: !model.isConverting,
                    identifier: "pad.scanPaper"
                ) {
                    onScanPaper?()
                }
            }

            Button {
                openPack()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            MDKicker(text: L10n.t("PACK FOR AI"))
                            if !model.store.isUnlocked {
                                MDProBadge()
                            }
                        }
                        Text(L10n.t("Merge documents into one token budget."))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.tertiary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.elevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.accent.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(PressScaleButtonStyle(scale: 0.99))
            .accessibilityIdentifier("pad.pack")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func openPack() {
        if model.store.isUnlocked {
            model.preparePackForPresentation()
            showPack = true
        } else {
            model.showPaywall(.batchPack)
        }
    }

    // MARK: - Middle

    @ViewBuilder
    private var middleColumn: some View {
        if let record = model.activeRecord {
            let effectiveMD = model.effectiveMarkdown(for: record)
            ReaderContent(
                model: model,
                record: record,
                isPad: true,
                viewMode: $padMode,
                showOutline: $showOutline,
                showExporter: $showExporter
            )
            .fileExporter(
                isPresented: $showExporter,
                document: MarkdownFileDocument(text: effectiveMD),
                contentType: MarkdownFileDocument.readableContentTypes.first ?? .plainText,
                defaultFilename: ReaderScreen.exportFilename(for: record)
            ) { result in
                switch result {
                case .success:
                    MDHaptics.success()
                    model.showToast(L10n.t("Saved .md"))
                case .failure(let error):
                    if (error as NSError).code == NSUserCancelledError { return }
                    model.showToast(L10n.t("Couldn’t save the file."))
                }
            }
            .sheet(isPresented: $showOutline) {
                OutlineSlicerSheet(
                    model: model,
                    record: record,
                    onClose: { showOutline = false },
                    onJump: { index in
                        model.jump(toBlock: index)
                        showOutline = false
                    }
                )
                .applyTheme(theme)
            }
        } else {
            VStack(spacing: 14) {
                MDEmptyState(
                    systemImage: "doc.text",
                    title: L10n.t("No document open"),
                    message: L10n.t("Pick a file from the left, drop a file here, or convert a new one.")
                )
                MDSecondaryButton(
                    title: L10n.t("Try sample report"),
                    systemImage: "doc.text.magnifyingglass",
                    identifier: "pad.sample"
                ) {
                    model.openSample(push: false)
                }
                .frame(maxWidth: 240)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.background.ignoresSafeArea())
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailColumn: some View {
        if let record = model.activeRecord {
            AuditReportPanel(model: model, record: record)
        } else {
            VStack {
                MDEmptyState(
                    systemImage: "checklist",
                    title: L10n.t("Audit ready when you are"),
                    message: L10n.t("Open a document to see its A1–A7 readiness report.")
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.background.ignoresSafeArea())
        }
    }
}

private struct PadFileRow: View {
    let entry: ConversionHistoryEntry
    let isSelected: Bool
    @Environment(\.mdTheme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            FormatBadge(formatTag: entry.sourceFormat, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.sourceName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                Text("\(MDFormat.label(for: entry.sourceFormat)) · \(MDTokenFormat.compact(entry.approxTokens))")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            AuditStatusBadge(
                passedChecks: entry.passedChecks,
                totalChecks: entry.totalChecks,
                issueCount: entry.issueCount
            )
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? theme.elevated : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isSelected ? theme.accent.opacity(0.45) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

struct AuditReportPanel: View {
    @Bindable var model: MDAppModel
    let record: ReaderRecord
    @Environment(\.mdTheme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t("Audit Report"))
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(theme.ink)
                            Text(L10n.t("A1–A7 readiness"))
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(theme.tertiary)
                        }
                        Spacer(minLength: 8)
                        if !record.hasIssues {
                            Text(L10n.t("AI-ready"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.success)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Capsule(style: .continuous).fill(theme.successSoft))
                        }
                    }
                    AuditReportContent(
                        record: record,
                        isPro: model.store.isUnlocked,
                        sensitiveCount: model.activeRedactionCount,
                        isRedacted: model.isRedactionEnabled,
                        onApplyFix: { _ = model.applyAutoFix() },
                        onApplyRuleFix: { _ = model.applyRuleFix($0) },
                        onRequestPaywall: { model.showPaywall($0) },
                        onToggleRedaction: { model.toggleRedaction() },
                        onJump: { model.jump(toBlock: $0) }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 20)
            }

            VStack(spacing: 0) {
                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)
                VStack(spacing: 8) {
                    MDSecondaryButton(
                        title: model.store.isUnlocked && record.hasIssues
                            ? L10n.t("Copy Fixed Markdown")
                            : L10n.t("Copy MD"),
                        systemImage: "doc.on.doc",
                        identifier: "audit.copyFixed"
                    ) {
                        model.copyFixedOrCurrent()
                    }
                    Text(L10n.t("Fixes run on-device. Nothing is uploaded."))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(theme.tertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 14)
                .background(theme.elevated)
            }
        }
        .background(theme.background.ignoresSafeArea())
    }
}
