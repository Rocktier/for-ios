import SwiftUI
import Observation
import UniformTypeIdentifiers
import LongownCore
import LongownData
import LongownUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(StoreManager.self) private var store
    @Environment(ThemeController.self) private var themeController
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var showOnboarding: Bool = LongownOnboardingView.shouldPresent()
    @State private var isReplayingOnboarding = false
    @State private var pendingPaywallAfterOnboarding = false
    @State private var sellItem: OwnedItem?
    /// 付费墙只在根部唯一呈现；被 sheet 盖住时先关 sheet，再在 onDismiss 弹墙。
    @State private var pendingPaywallAfterAdd = false
    @State private var pendingPaywallAfterShare = false
    @State private var pendingShareThesisAfterCalibrator = false
    /// 购买/恢复进行中不允许 onDismiss 提前清空 `pendingDraft`，消灭第 4 件草稿丢失竞态。
    @State private var isPurchasing = false

    private var theme: Theme { themeController.resolve(for: systemScheme) }

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            tabContent(showingPaywall: $model.showingPaywall, limitMessage: $model.limitMessage)
        }
        .applyTheme(theme)
        // 根级提示：保存/更新/删除失败等非付费墙报错也要可见（付费墙 sheet 打开期间由 sheet 自己提示）。
        .alert(
            String(localized: "Notice"),
            isPresented: Binding(
                get: { model.limitMessage != nil && !model.showingPaywall },
                set: { if !$0 { model.limitMessage = nil } }
            )
        ) {
            Button(String(localized: "OK"), role: .cancel) { model.limitMessage = nil }
        } message: {
            Text(model.limitMessage ?? "")
        }
        .alert(
            String(localized: "Import JSON Backup"),
            isPresented: Binding(
                get: { model.pendingImportItems != nil },
                set: { if !$0 { model.pendingImportItems = nil } }
            )
        ) {
            Button(String(localized: "Import")) {
                Task { await model.confirmImportBackup() }
            }
            Button(String(localized: "Cancel"), role: .cancel) {
                model.pendingImportItems = nil
            }
        } message: {
            Text(String(
                format: NSLocalizedString("Merge %lld items from this backup into your ledger? Newer versions are preserved.", comment: ""),
                model.pendingImportItems?.count ?? 0
            ))
        }
        .fileImporter(
            isPresented: $model.showingImportBackup,
            allowedContentTypes: [.json]
        ) { result in
            switch result {
            case .success(let url):
                model.prepareImportBackup(from: url)
            case .failure(let error):
                model.limitMessage = error.localizedDescription
            }
        }
        // Pro 主题门控的另一半：光在选择器里画锁不够，已选中的状态也要跟着权益收敛。
        .task {
            themeController.syncEntitlement(with: store.state)
            if store.state == .purchased {
                await handleUnlocked()
            }
        }
        .onChange(of: store.state) { _, state in
            themeController.syncEntitlement(with: state)
            if state == .purchased {
                Task { await handleUnlocked() }
            }
        }
        // 单一付费墙 presenter：全 App 只此一处弹 paywall。Add / 根部分享
        // 等 sheet 遮挡时先收 sheet，在 onDismiss 里再弹墙，避免嵌套 sheet 竞态。
        .sheet(isPresented: $model.showingPaywall, onDismiss: {
            if !store.isUnlocked && !isPurchasing {
                model.pendingDraft = nil
                model.limitPreview = nil
            }
        }) {
            paywallSheet(showingPaywall: $model.showingPaywall, limitMessage: $model.limitMessage)
                .applyTheme(theme)
        }
        .sheet(isPresented: $model.showingAdd, onDismiss: {
            if pendingPaywallAfterAdd {
                pendingPaywallAfterAdd = false
                model.showingPaywall = true
            }
        }) {
            AddItemSheet(
                defaultCurrency: model.currencyCode,
                canSave: true,
                isPro: store.isUnlocked,
                proPaywall: { close in
                    AnyView(paywall(onClose: close).applyTheme(theme))
                },
                onSave: { saveDraft($0, editing: nil) },
                onLimitReached: reachedLimit,
                onClose: { model.showingAdd = false }
            )
            .applyTheme(theme)
        }
        .sheet(isPresented: $model.showingCalibrator, onDismiss: {
            if pendingShareThesisAfterCalibrator {
                pendingShareThesisAfterCalibrator = false
                model.rootShareTemplate = .purchaseThesis
            }
        }) {
            PreBuyCalibratorSheet(
                existingItems: model.items,
                defaultCurrency: model.currencyCode,
                onSaveWatchlist: { draft, _ in
                    Task {
                        if !store.isUnlocked {
                            FreeUsage.recordPreBuyUse()
                        }
                        await model.add(draft: draft)
                        model.filter = .watchlist
                        model.showingCalibrator = false
                    }
                },
                onShareThesis: { name, code, projection in
                    model.shareThesisName = name
                    model.shareThesisCurrencyCode = code
                    model.shareThesisProjection = projection
                    model.shareItemId = nil
                    model.shareResaleEstimate = nil
                    pendingShareThesisAfterCalibrator = true
                    model.showingCalibrator = false
                },
                onClose: { model.showingCalibrator = false }
            )
            .applyTheme(theme)
        }
        .sheet(item: $model.rootShareTemplate, onDismiss: {
            if pendingPaywallAfterShare {
                pendingPaywallAfterShare = false
                model.showingPaywall = true
            }
        }) { template in
            NavigationStack {
                shareStudioView(
                    template: template,
                    initialItemId: model.shareItemId,
                    onProTemplateLocked: {
                        model.limitMessage = String(localized: "Pro unlocks every share template.")
                        model.rootShareTemplate = nil
                        model.shareItemId = nil
                        model.shareResaleEstimate = nil
                        model.shareThesisProjection = nil
                        pendingPaywallAfterShare = true
                    },
                    onClose: {
                        model.rootShareTemplate = nil
                        model.shareItemId = nil
                        model.shareResaleEstimate = nil
                        model.shareThesisProjection = nil
                    }
                )
            }
            .applyTheme(theme)
        }
        .sheet(item: $model.exportFile) { file in
            exportSheet(file)
        }
        .fullScreenCover(isPresented: $showOnboarding, onDismiss: {
            isReplayingOnboarding = false
            if pendingPaywallAfterOnboarding {
                pendingPaywallAfterOnboarding = false
                if !store.isUnlocked {
                    model.showingPaywall = true
                }
            }
        }) {
            LongownOnboardingView(onFinish: {
                LongownOnboardingView.markCompleted()
                if !isReplayingOnboarding && !store.isUnlocked {
                    pendingPaywallAfterOnboarding = true
                }
            })
            .applyTheme(theme)
        }
    }

    @ViewBuilder
    private func itemsTab(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        #if os(iOS)
        if horizontalSizeClass == .regular {
            splitItemsTab(showingPaywall: showingPaywall, limitMessage: limitMessage)
        } else {
            compactItemsTab(showingPaywall: showingPaywall, limitMessage: limitMessage)
        }
        #else
        compactItemsTab(showingPaywall: showingPaywall, limitMessage: limitMessage)
        #endif
    }

    private func itemsListView(showingPaywall: Binding<Bool>) -> some View {
        ItemsView(
            items: model.items,
            summary: model.summary,
            filter: model.filter,
            currencyCode: model.currencyCode,
            photos: model.photos,
            onFilter: { model.filter = $0 },
            // Free users can always open AddItemSheet; the save path handles the limit.
            onAdd: {
                model.showingAdd = true
            },
            onCalibrate: {
                openCalibrator()
            },
            onSelect: { item in
                if item.id == AppModel.proItemID {
                    showingPaywall.wrappedValue = true
                } else {
                    model.highlightedMilestoneBadge = nil
                    // Switching the detail column must not carry a stale edit or
                    // share destination from the previous item into the new one.
                    model.editingItem = nil
                    model.shareTemplate = nil
                    model.shareItemId = nil
                    model.shareResaleEstimate = nil
                    model.shareThesisProjection = nil
                    model.selectedItem = item
                }
            },
            onShare: { item in
                model.shareItemId = item.id
                model.shareResaleEstimate = nil
                model.shareThesisProjection = nil
                model.rootShareTemplate = .singleItem
            },
            onDelete: { item in Task { await model.delete(item) } },
            onConvertWatchlist: { item in Task { await model.convertConsideringToActive(item) } },
            onLoadSamples: { Task { await model.loadSampleItems() } }
        )
    }

    private func compactItemsTab(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        @Bindable var model = model
        return NavigationStack {
            itemsListView(showingPaywall: showingPaywall)
                .navigationDestination(item: $model.selectedItem) { item in
                    detailWithDestinations(item)
                }
                .alert(String(localized: "Sold Price"), isPresented: Binding(
                    get: { sellItem != nil },
                    set: { if !$0 { sellItem = nil } }
                )) {
                    TextField("0.00", text: $model.soldPriceInput)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    Button(String(localized: "Confirm")) {
                        if let item = sellItem { Task { await model.markSold(item) } }
                        sellItem = nil
                    }
                    Button(String(localized: "Cancel"), role: .cancel) { sellItem = nil }
                }
        }
    }

    #if os(iOS)
    private func splitItemsTab(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        @Bindable var model = model
        return NavigationSplitView {
            itemsListView(showingPaywall: showingPaywall)
                .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 420)
        } detail: {
            NavigationStack {
                Group {
                    if let item = model.selectedItem {
                        detailWithDestinations(item)
                    } else {
                        splitPlaceholder
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.background.ignoresSafeArea())
            }
        }
        .alert(String(localized: "Sold Price"), isPresented: Binding(
            get: { sellItem != nil },
            set: { if !$0 { sellItem = nil } }
        )) {
            TextField("0.00", text: $model.soldPriceInput)
                .keyboardType(.decimalPad)
            Button(String(localized: "Confirm")) {
                if let item = sellItem { Task { await model.markSold(item) } }
                sellItem = nil
            }
            Button(String(localized: "Cancel"), role: .cancel) { sellItem = nil }
        }
    }

    private var splitPlaceholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "gauge.with.dots.needle.33percent")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(theme.accentText)
            Text(String(localized: "Select an item to see its cost curve, warranty and service log."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                openCalibrator()
            } label: {
                Label(String(localized: "Pre-Buy"), systemImage: "gauge.with.dots.needle.33percent")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accent)
            .accessibilityIdentifier("ipad.preBuy")
        }
        .padding(28)
    }
    #endif

    @ViewBuilder
    private func detailWithDestinations(_ item: OwnedItem) -> some View {
        @Bindable var model = model
        detailView(item)
            .navigationDestination(item: $model.editingItem) { editing in
                AddItemSheet(
                    editing: editing,
                    initialPhotoData: model.photos[editing.id],
                    initialReceiptPhotoData: model.receiptPhotos[editing.id],
                    canSave: true,
                    isPro: store.isUnlocked,
                    proPaywall: { close in
                        AnyView(paywall(onClose: close).applyTheme(theme))
                    },
                    onSave: { saveDraft($0, editing: editing) },
                    onLimitReached: reachedLimit,
                    onClose: { model.editingItem = nil },
                    embedded: true
                )
            }
            .navigationDestination(item: $model.shareTemplate) { template in
                shareStudioView(
                    template: template,
                    initialItemId: model.shareItemId ?? model.selectedItem?.id,
                    onProTemplateLocked: {
                        model.limitMessage = String(localized: "Pro unlocks every share template.")
                        model.showingPaywall = true
                    },
                    onClose: {
                        model.shareTemplate = nil
                        model.shareResaleEstimate = nil
                    }
                )
            }
    }

    @ViewBuilder
    private func tabContent(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        @Bindable var model = model
        itemsTab(showingPaywall: showingPaywall, limitMessage: limitMessage)
            .tabItem {
                Label(String(localized: "Items"), systemImage: "square.stack")
                    .accessibilityIdentifier("tab.items")
            }
            .tag(0)

        NavigationStack {
            InsightsView(
                items: model.items,
                summary: model.summary,
                currencyCode: model.currencyCode,
                onShare: {
                    model.shareResaleEstimate = nil
                    model.shareThesisProjection = nil
                    model.rootShareTemplate = .collectionSnapshot
                },
                onSelect: { item in
                    model.selectedTab = 0
                    model.filter = item.status == .active ? .active : .archived
                    model.highlightedMilestoneBadge = nil
                    model.selectedItem = item
                }
            )
        }
        .tabItem {
            Label(String(localized: "Insights"), systemImage: "chart.bar")
                .accessibilityIdentifier("tab.insights")
        }
        .tag(1)

        NavigationStack {
            SettingsView(
                themeID: themeController.themeID,
                currencyCode: model.currencyCode,
                isPro: store.isUnlocked,
                notificationsEnabled: model.notificationsEnabled,
                onTheme: { themeController.themeID = $0 },
                onCurrency: { model.currencyCode = $0 },
                onToggleNotifications: { enabled in
                    Task { await model.setNotificationsEnabled(enabled) }
                },
                onExportCSV: { if store.isUnlocked { model.exportCSV() } else { showingPaywall.wrappedValue = true } },
                onExportJSON: { if store.isUnlocked { model.exportJSON() } else { showingPaywall.wrappedValue = true } },
                onImportJSON: { model.showingImportBackup = true },
                onExportPDF: { if store.isUnlocked { model.exportPDF(theme: theme) } else { showingPaywall.wrappedValue = true } },
                onPro: { showingPaywall.wrappedValue = true },
                onReplayOnboarding: {
                    LongownOnboardingView.reset()
                    isReplayingOnboarding = true
                    showOnboarding = true
                }
            )
        }
        .tabItem {
            Label(String(localized: "Settings"), systemImage: "gearshape")
                .accessibilityIdentifier("tab.settings")
        }
        .tag(2)
    }

    private func saveDraft(_ draft: OwnedItemDraft, editing: OwnedItem?) {
        Task {
            if let editing {
                var updated = editing
                updated.name = draft.name
                updated.categoryRaw = draft.category.rawValue
                updated.price = draft.price
                updated.currencyCode = draft.currencyCode
                updated.purchasedAt = draft.purchasedAt
                updated.warrantyExpiresAt = draft.warrantyExpiresAt
                updated.note = draft.note
                updated.trackingModeRaw = draft.trackingMode.rawValue
                updated.usageCount = draft.usageCount
                updated.serialNumber = draft.serialNumber
                updated.maintenanceIntervalDays = draft.maintenanceIntervalDays
                if draft.receiptPhotoData != nil {
                    updated.receiptPhotoFilename = "receipt.jpg"
                }
                await model.update(updated)
                if let data = draft.photoData {
                    try? await model.setPhoto(data, for: updated.id)
                }
                if let receipt = draft.receiptPhotoData {
                    try? await model.setReceiptPhoto(receipt, for: updated.id)
                }
                model.editingItem = nil
                return
            }
            if draft.status == .active && !store.isUnlocked && model.quotaCount >= 3 {
                // Fourth-item preview: don't save; show the entered item + blurred
                // Cost/day estimate above the paywall, then let the user decide.
                let draftItem = OwnedItem(
                    name: draft.name,
                    category: draft.category,
                    price: draft.price,
                    currencyCode: draft.currencyCode,
                    purchasedAt: draft.purchasedAt,
                    trackingMode: draft.trackingMode,
                    usageCount: draft.usageCount
                )
                model.limitPreview = LimitPreview(
                    name: draft.name,
                    estimatedDailyCost: OwnershipEngine.effectiveCost(of: draftItem),
                    currencyCode: draft.currencyCode
                )
                // 暂存草稿：买完 Pro 自动落库；先收 Add sheet，再由 onDismiss 弹唯一付费墙。
                model.pendingDraft = draft
                model.showingAdd = false
                pendingPaywallAfterAdd = true
                return
            }
            await model.add(draft: draft)
            model.showingAdd = false
        }
    }

    private func openCalibrator() {
        if store.isUnlocked || FreeUsage.remainingPreBuys() > 0 {
            model.showingCalibrator = true
        } else {
            model.showingPaywall = true
        }
    }

    private func reachedLimit() {
        model.limitMessage = String(localized: "Free plan holds 3 active items. Archive one or unlock Pro.")
        if model.showingAdd {
            model.showingAdd = false
            pendingPaywallAfterAdd = true
        } else {
            model.showingPaywall = true
        }
    }

    /// Entitlement just became purchased: clean the demo sample and flush any
    /// draft staged behind the paywall.
    private func handleUnlocked() async {
        await model.cleanupProSampleIfNeeded()
        guard let draft = model.pendingDraft else { return }
        model.pendingDraft = nil
        model.limitPreview = nil
        await model.add(draft: draft)
        if model.showingPaywall {
            model.showingPaywall = false
        }
    }

    private func comparisonItem(for item: OwnedItem) -> OwnedItem? {
        let active = model.items.filter { $0.status == .active }
        guard active.count >= 3 else { return nil }
        let current = OwnershipEngine.effectiveCost(of: item)
        return active
            .filter { $0.id != item.id && OwnershipEngine.effectiveCost(of: $0) > current }
            .min { OwnershipEngine.effectiveCost(of: $0) < OwnershipEngine.effectiveCost(of: $1) }
    }

    @ViewBuilder
    private func detailView(_ item: OwnedItem) -> some View {
        ItemDetailView(
            item: item,
            photoData: model.photos[item.id],
            receiptPhotoData: model.receiptPhotos[item.id],
            onRetire: { Task { await model.markRetired(item) } },
            onSold: { sellItem = item },
            onEdit: { model.editingItem = item },
            onDelete: { Task { await model.delete(item) } },
            onRestore: { Task { await model.restoreToActive(item) } },
            onShare: {
                model.shareItemId = item.id
                model.shareResaleEstimate = nil
                model.shareThesisProjection = nil
                model.shareTemplate = $0
            },
            onAddUse: { Task { await model.addUse(item) } },
            onClose: { model.selectedItem = nil },
            comparisonItem: comparisonItem(for: item),
            onShareResale: { estimate in
                model.shareItemId = item.id
                model.shareResaleEstimate = estimate
                model.shareThesisProjection = nil
                model.shareTemplate = .resale
            },
            onAddEvent: { event in
                Task { await model.addLedgerEvent(event, to: item) }
            },
            onDeleteEvent: { eventID in
                Task { await model.removeLedgerEvent(eventID, from: item) }
            },
            onExportProvenance: { hidePrice, maskSerial in
                if store.isUnlocked {
                    model.exportProvenancePDF(
                        for: item,
                        hidePurchasePrice: hidePrice,
                        maskSerialNumber: maskSerial
                    )
                } else {
                    model.showingPaywall = true
                }
            },
            onConvertToActive: {
                Task { await model.convertConsideringToActive(item) }
            },
            highlightedMilestoneBadge: model.highlightedMilestoneBadge
        )
    }

    private func shareStudioView(
        template: ShareTemplate,
        initialItemId: UUID?,
        onProTemplateLocked: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) -> some View {
        @Bindable var model = model
        return ShareStudioView(
            isPro: store.isUnlocked,
            onProTemplateLocked: onProTemplateLocked,
            items: model.items,
            summary: model.summary,
            currencyCode: model.currencyCode,
            photos: model.photos,
            initialTemplate: template,
            initialItemId: initialItemId,
            resaleEstimate: model.shareResaleEstimate,
            thesisName: model.shareThesisName,
            thesisCurrencyCode: model.shareThesisCurrencyCode,
            thesisProjection: model.shareThesisProjection,
            onExport: { model.saveShareImage($0) },
            onClose: onClose
        )
        .sheet(item: $model.shareFile) { file in
            #if os(iOS)
            ActivityShareSheet(items: [file.url])
                .ignoresSafeArea()
                .applyTheme(theme)
            #else
            NavigationStack {
                ShareLink(item: file.url)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(localized: "Close")) { model.shareFile = nil }
                        }
                    }
            }
            .applyTheme(theme)
            #endif
        }
    }

    #if os(iOS)
    @ViewBuilder
    private func exportSheet(_ file: ShareFile) -> some View {
        ActivityShareSheet(items: [file.url])
            .ignoresSafeArea()
            .applyTheme(theme)
    }
    #else
    @ViewBuilder
    private func exportSheet(_ file: ShareFile) -> some View {
        NavigationStack {
            ShareLink(item: file.url)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(String(localized: "Close")) { model.exportFile = nil }
                    }
                }
        }
        .applyTheme(theme)
    }
    #endif

    private func paywall(onClose: @escaping () -> Void) -> some View {
        PaywallView(
            product: store.product,
            isUnlocked: store.isUnlocked,
            preview: model.limitPreview.map {
                PaywallPreview(
                    name: $0.name,
                    estimatedDailyCost: $0.estimatedDailyCost,
                    currencyCode: $0.currencyCode
                )
            },
            onPurchase: {
                Task {
                    isPurchasing = true
                    defer { isPurchasing = false }
                    do { try await store.purchase() }
                    catch { model.limitMessage = error.localizedDescription }
                }
            },
            onRestore: {
                Task {
                    isPurchasing = true
                    defer { isPurchasing = false }
                    do { try await store.restore() }
                    catch { model.limitMessage = error.localizedDescription }
                }
            },
            onError: { model.limitMessage = $0 },
            onClose: onClose
        )
    }

    @ViewBuilder
    private func paywallSheet(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        paywall(onClose: {
            showingPaywall.wrappedValue = false
            model.pendingDraft = nil
            model.limitPreview = nil
        })
            .alert(
                String(localized: "Notice"),
                isPresented: Binding(
                    get: { limitMessage.wrappedValue != nil },
                    set: { if !$0 { limitMessage.wrappedValue = nil } }
                )
            ) {
                Button(String(localized: "OK"), role: .cancel) { limitMessage.wrappedValue = nil }
            } message: {
                Text(limitMessage.wrappedValue ?? "")
            }
    }
}

#if os(iOS)
/// 直接唤起系统原生分享面板（自带关闭与存图/存文件能力），避免弹出只有孤立 ShareLink 的空白页。
private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
