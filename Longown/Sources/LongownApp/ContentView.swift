import SwiftUI
import Observation
import LongownCore
import LongownData
import LongownUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(StoreManager.self) private var store
    @Environment(ThemeController.self) private var themeController
    @Environment(\.colorScheme) private var systemScheme

    @State private var sellItem: OwnedItem?
    
    private var theme: Theme { themeController.resolve(for: systemScheme) }

    var body: some View {
        @Bindable var model = model
        TabView {
            tabContent(showingPaywall: $model.showingPaywall, limitMessage: $model.limitMessage)
        }
            .applyTheme(theme)
            // 每个 sheet 只挂在一个 presenter 上：同一 presenter 同时只能存在一个 sheet，
            // 叠放会被 iOS 静默丢弃。编辑/分享挂在详情 sheet 内，付费挂在 Settings 与 Add sheet 内。
            .sheet(isPresented: $model.showingAdd) {
                addSheetContent(
                    editing: nil,
                    showingPaywall: $model.showingPaywall,
                    limitMessage: $model.limitMessage
                )
                .applyTheme(theme)
            }
            .sheet(item: $model.selectedItem) { item in
                NavigationStack { detailSheet(item) }
                    .applyTheme(theme)
                    .sheet(item: $model.editingItem) { editing in
                        addSheetContent(
                            editing: editing,
                            showingPaywall: $model.showingPaywall,
                            limitMessage: $model.limitMessage
                        )
                        .applyTheme(theme)
                    }
                    .sheet(item: $model.shareTemplate) { template in
                        NavigationStack {
                            ShareStudioView(
                                isPro: store.isUnlocked,
                                onProTemplateLocked: {
                                    model.limitMessage = String(localized: "Pro unlocks every share template.")
                                    model.shareTemplate = nil
                                    model.selectedItem = nil
                                    Task {
                                        try? await Task.sleep(nanoseconds: 400_000_000)
                                        model.showingPaywall = true
                                    }
                                },
                                items: model.items,
                                summary: model.summary,
                                currencyCode: model.currencyCode,
                                photos: model.photos,
                                initialTemplate: template,
                                initialItemId: model.shareItemId ?? model.selectedItem?.id,
                                onExport: { model.saveShareImage($0) },
                                onClose: { model.shareTemplate = nil }
                            )
                        }
                        .applyTheme(theme)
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
            .sheet(item: $model.exportFile) { file in
                #if os(iOS)
                ActivityShareSheet(items: [file.url])
                    .ignoresSafeArea()
                    .applyTheme(theme)
                #else
                NavigationStack {
                    ShareLink(item: file.url)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button(String(localized: "Close")) { model.exportFile = nil }
                            }
                        }
                }
                .applyTheme(theme)
                #endif
            }
    }

    @ViewBuilder
    private func tabContent(showingPaywall: Binding<Bool>, limitMessage: Binding<String?>) -> some View {
        NavigationStack {
            ItemsView(
                items: model.items,
                summary: model.summary,
                filter: model.filter,
                currencyCode: model.currencyCode,
                photos: model.photos,
                onFilter: { model.filter = $0 },
                onAdd: {
                    if model.canAdd {
                        model.showingAdd = true
                    } else {
                        reachedLimit()
                        showingPaywall.wrappedValue = true
                    }
                },
                onSelect: { model.selectedItem = $0 },
                onShare: { item in
                    model.shareItemId = item.id
                    model.shareTemplate = .singleItem
                },
                onLoadSamples: { Task { await model.loadSampleItems() } }
            )
        }
        .tabItem {
            Label(String(localized: "Items"), systemImage: "square.stack")
                .accessibilityIdentifier("tab.items")
        }

        NavigationStack {
            InsightsView(
                items: model.items,
                summary: model.summary,
                currencyCode: model.currencyCode,
                onShare: { model.shareTemplate = .collectionSnapshot }
            )
        }
        .tabItem {
            Label(String(localized: "Insights"), systemImage: "chart.bar")
                .accessibilityIdentifier("tab.insights")
        }

        NavigationStack {
            SettingsView(
                themeID: themeController.themeID,
                currencyCode: model.currencyCode,
                isPro: store.isUnlocked,
                onTheme: { themeController.themeID = $0 },
                onCurrency: { model.currencyCode = $0 },
                onExportCSV: { if store.isUnlocked { model.exportCSV() } else { showingPaywall.wrappedValue = true } },
                onExportJSON: { if store.isUnlocked { model.exportJSON() } else { showingPaywall.wrappedValue = true } },
                onExportPDF: { if store.isUnlocked { model.exportPDF() } else { showingPaywall.wrappedValue = true } },
                onPro: { showingPaywall.wrappedValue = true },
                onProThemeLocked: {
                    Task {
                        try? await Task.sleep(nanoseconds: 400_000_000)
                        showingPaywall.wrappedValue = true
                    }
                }
            )
        }
        .sheet(isPresented: showingPaywall) {
            paywallSheet(showingPaywall: showingPaywall, limitMessage: limitMessage)
                .applyTheme(theme)
        }
        .tabItem {
            Label(String(localized: "Settings"), systemImage: "gearshape")
                .accessibilityIdentifier("tab.settings")
        }
    }

    @ViewBuilder
    private func addSheetContent(
        editing: OwnedItem?,
        showingPaywall: Binding<Bool>,
        limitMessage: Binding<String?>
    ) -> some View {
        Group {
            if let editing {
                AddItemSheet(
                    editing: editing,
                    canSave: true,
                    onSave: { saveDraft($0, editing: editing) },
                    onLimitReached: reachedLimit,
                    onClose: { model.editingItem = nil }
                )
            } else {
                AddItemSheet(
                    defaultCurrency: model.currencyCode,
                    canSave: model.canAdd,
                    onSave: { saveDraft($0, editing: nil) },
                    onLimitReached: reachedLimit,
                    onClose: { model.showingAdd = false }
                )
            }
        }
        .sheet(isPresented: showingPaywall) {
            paywallSheet(showingPaywall: showingPaywall, limitMessage: limitMessage)
                .applyTheme(theme)
        }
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
                await model.update(updated)
                if let data = draft.photoData {
                    try? await model.setPhoto(data, for: updated.id)
                }
            } else {
                await model.add(draft: draft)
            }
            model.editingItem = nil
            model.showingAdd = false
        }
    }

    private func reachedLimit() {
        model.limitMessage = String(localized: "Free plan holds 3 active items. Archive one or unlock Pro.")
        model.showingPaywall = true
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
    private func detailSheet(_ item: OwnedItem) -> some View {
        ItemDetailView(
            item: item,
            currencyCode: model.currencyCode,
            photoData: model.photos[item.id],
            onRetire: { Task { await model.markRetired(item) } },
            onSold: { sellItem = item },
            onEdit: { model.editingItem = item },
            onShare: { model.shareTemplate = $0 },
            onAddUse: { Task { await model.addUse(item) } },
            onClose: { model.selectedItem = nil },
            comparisonItem: comparisonItem(for: item)
        )
    }

    private func paywall(onClose: @escaping () -> Void) -> some View {
        PaywallView(
            product: store.product,
            isUnlocked: store.isUnlocked,
            onPurchase: {
                Task {
                    do { try await store.purchase() }
                    catch { model.limitMessage = error.localizedDescription }
                }
            },
            onRestore: {
                Task {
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
        paywall(onClose: { showingPaywall.wrappedValue = false })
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
