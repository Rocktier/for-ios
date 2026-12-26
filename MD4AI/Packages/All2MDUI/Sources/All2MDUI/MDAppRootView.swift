import SwiftUI
import All2MDCore
import All2MDData

public struct MDAppRootView: View {
    @Bindable var model: MDAppModel
    private let onScanPaper: (() -> Void)?
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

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
                    model.showToast(L10n.t("Pro unlocked. Thank you!"))
                }
            )
        }
    }
}
