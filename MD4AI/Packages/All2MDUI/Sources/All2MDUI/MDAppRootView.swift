import SwiftUI
import All2MDCore
import All2MDData

public extension Notification.Name {
    static let mdShowOnboarding = Notification.Name("md4ai.showOnboarding")
}

public struct MDAppRootView: View {
    @Bindable var model: MDAppModel
    private let onScanPaper: (() -> Void)?
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showOnboarding = false
    @State private var isReplayingOnboarding = false

    public init(model: MDAppModel, onScanPaper: (() -> Void)? = nil) {
        self._model = Bindable(wrappedValue: model)
        self.onScanPaper = onScanPaper
    }

    private var effectiveTheme: MDTheme {
        let scheme = model.overrideColorScheme ?? systemScheme
        return MDTheme.resolved(scheme)
    }

    public var body: some View {
        let theme = effectiveTheme
        Group {
            if horizontalSizeClass == .regular {
                PadWorkbenchView(model: model, onScanPaper: onScanPaper)
            } else {
                compactRoot
            }
        }
        .applyTheme(theme)
        .preferredColorScheme(model.overrideColorScheme)
        .sheet(item: $model.activeSheet) { sheet in
            sheetContent(sheet)
                .applyTheme(theme)
                .preferredColorScheme(model.overrideColorScheme)
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                MDToast(message: toast)
                    .padding(.horizontal, 20)
                    .padding(.bottom, horizontalSizeClass == .regular ? 24 : 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.toast)
        .overlay {
            if showOnboarding {
                MDOnboardingView { completedAll in
                    MDOnboardingView.markCompleted()
                    showOnboarding = false
                    let replay = isReplayingOnboarding
                    isReplayingOnboarding = false
                    if completedAll && !replay && !ProcessInfo.processInfo.arguments.contains("-uiTestSkipOnboarding") && model.store.state != .purchased {
                        model.openDemoContract()
                    }
                }
                .applyTheme(theme)
                .preferredColorScheme(model.overrideColorScheme)
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: showOnboarding)
        .onReceive(NotificationCenter.default.publisher(for: .mdShowOnboarding)) { _ in
            model.closeSheet()
            isReplayingOnboarding = true
            showOnboarding = true
        }
        .onAppear {
            if MDOnboardingView.shouldPresent() {
                showOnboarding = true
            }
        }
        .task {
            await model.bootstrap()
        }
    }

    private var compactRoot: some View {
        NavigationStack(path: $model.path) {
            WorkbenchHomeView(model: model, onScanPaper: onScanPaper)
                .navigationDestination(for: MDAppModel.Route.self) { route in
                    switch route {
                    case .reader:
                        ReaderScreen(model: model)
                    case .audit:
                        AuditReportScreen(model: model)
                    case .pack:
                        PackForAIView(model: model)
                    case .history:
                        HistoryListScreen(model: model)
                    case .settings:
                        SettingsView(model: model)
                    }
                }
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: MDAppModel.ActiveSheet) -> some View {
        switch sheet {
        case .settings:
            NavigationStack {
                SettingsView(model: model)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L10n.t("Close")) {
                                model.closeSheet()
                            }
                            .accessibilityIdentifier("settings.close")
                        }
                    }
            }
        case .paywall(let reason):
            PaywallView(
                store: model.store,
                reason: reason,
                onClose: { model.closeSheet() },
                onUnlocked: {
                    model.closeSheet()
                    MDHaptics.success()
                    model.showToast(L10n.t("Pro unlocked. Thank you!"))
                    Task {
                        await model.resumePendingOCRAfterUnlock()
                    }
                }
            )
        case .unmaskReply:
            UnmaskReplySheet(model: model, onClose: { model.closeSheet() })
        case .redactionInspector:
            RedactionInspectorSheet(model: model, onClose: { model.closeSheet() })
        }
    }
}
