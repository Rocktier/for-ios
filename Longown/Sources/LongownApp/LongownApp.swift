import SwiftUI
import SwiftData
import LongownData
import LongownUI

@main
struct LongownApp: App {
    @State private var container = Persistence.makeContainer()
    @State private var store = StoreManager()
    @State private var themeController = ThemeController()
    @State private var appModel: AppModel?
    @Environment(\.colorScheme) private var systemScheme
    private let uiTestSeed = ProcessInfo.processInfo.arguments.contains("-uiTestSeed")

    var body: some Scene {
        WindowGroup {
            let rootTheme = themeController.resolve(for: systemScheme)
            Group {
                if let appModel {
                    ContentView()
                        .modifier(DynamicTypeOverride())
                        .environment(appModel)
                        .environment(store)
                        .environment(themeController)
                } else {
                    Text("Longown")
                }
            }
            .background(rootTheme.background.ignoresSafeArea())
            .applyTheme(rootTheme)
            .task {
                guard appModel == nil else { return }
                let repository = SwiftDataItemRepository(modelContainer: container)
                let model = AppModel(repository: repository)
                model.store = store
                appModel = model
                await model.load()
                if uiTestSeed { await model.seedDemoIfNeeded() }
                await store.configure()
            }
            .onOpenURL { url in
                guard url.scheme == "longown", url.host == "add" else { return }
                appModel?.showingAdd = true
            }
        }
    }
}

/// Only CI passes `-uiTestDynamicType`; production always follows system settings.
private struct DynamicTypeOverride: ViewModifier {
    private static let requested: DynamicTypeSize? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiTestDynamicType"),
              args.indices.contains(index + 1) else { return nil }
        switch args[index + 1].lowercased() {
        case "xxxl": return .xxxLarge
        case "accessibility3": return .accessibility3
        case "accessibility5": return .accessibility5
        default: return nil
        }
    }()

    func body(content: Content) -> some View {
        if let size = Self.requested { content.dynamicTypeSize(size) }
        else { content }
    }
}
