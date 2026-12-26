import SwiftUI

struct ContentView: View {
    @State private var selection: Tab = ContentView.launchTab
    @AppStorage("hasSeenArrivalChecklist") private var hasSeenChecklist = false
    @State private var showingChecklist = false
    @State private var survivalAnchor: String?

    enum Tab: Hashable {
        case home, stories, places, survival, plan
    }

    /// Debug-only screenshot hook. Compiled out of the App Store build.
    private static var launchTab: Tab {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-UITestTab"), index + 1 < args.count else {
            return .home
        }
        switch args[index + 1].lowercased() {
        case "stories": return .stories
        case "places": return .places
        case "survival": return .survival
        case "plan": return .plan
        default: return .home
        }
        #else
        return .home
        #endif
    }

    var body: some View {
        TabView(selection: $selection) {
            HomeView(tabSelection: $selection, survivalAnchor: $survivalAnchor)
                .tabItem { Label("Home", systemImage: "house") }
                .tag(Tab.home)

            ArticleListView()
                .tabItem { Label("Stories", systemImage: "book") }
                .tag(Tab.stories)

            PlacesView()
                .tabItem { Label("Places", systemImage: "mappin.and.ellipse") }
                .tag(Tab.places)

            SurvivalView(jumpToAnchor: $survivalAnchor)
                .tabItem { Label("Survival", systemImage: "cross.case") }
                .tag(Tab.survival)

            PlanTabView()
                .tabItem { Label("Plan", systemImage: "suitcase") }
                .tag(Tab.plan)
        }
        .tint(DesignSystem.accent)
        .sheet(isPresented: $showingChecklist) {
            OnboardingChecklistView { anchor in
                selection = .survival
                survivalAnchor = anchor
            }
        }
        .task {
            #if DEBUG
            // Debug screenshot runs must not be covered by the checklist sheet.
            let isUITest = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-UITest") }
            showingChecklist = !hasSeenChecklist && !isUITest
            #else
            showingChecklist = !hasSeenChecklist
            #endif
        }
        #if os(iOS)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(DesignSystem.surface, for: .tabBar)
        .onChange(of: selection) { _, _ in
            haptics(.light)
        }
        #endif
    }

    #if os(iOS)
    private func haptics(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    #endif
}
