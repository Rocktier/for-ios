import Foundation

@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var savedArticles: [FavoriteItem] = []
    @Published var savedPlaces: [FavoriteItem] = []
    @Published var savedTips: [FavoriteItem] = []

    private let store = FavoritesStore.shared
    private var articles: [String: ArticleSummary] = [:]
    private var places: [String: Place] = [:]
    private var tips: [String: Tip] = [:]

    func load() {
        let all = store.items
        savedArticles = all.filter { $0.type == .article }
        savedPlaces = all.filter { $0.type == .place }
        savedTips = all.filter { $0.type == .tip }
        loadContentIndexes()
    }

    var isEmpty: Bool { store.isEmpty }
    var totalCount: Int { store.totalCount }

    func remove(_ id: String) {
        store.remove(id)
        load()
    }

    /// Bookmarks store only a title and a summary, so tapping one has to be
    /// resolved back to the bundled item before it can push a detail screen.
    func article(for item: FavoriteItem) -> ArticleSummary? { articles[item.id] }
    func place(for item: FavoriteItem) -> Place? { places[item.id] }
    func tip(for item: FavoriteItem) -> Tip? { tips[item.id] }

    private func loadContentIndexes() {
        if articles.isEmpty, let list = try? FileCacheStore.loadArticles() {
            articles = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
        if places.isEmpty, let list = try? FileCacheStore.loadPlaces() {
            places = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
        if tips.isEmpty, let list = try? FileCacheStore.loadTips() {
            tips = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
        if articles.isEmpty || places.isEmpty || tips.isEmpty {
            Task { @MainActor in
                if self.articles.isEmpty {
                    let list = await ContentClient.shared.offlineFirstArticles()
                    self.articles = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
                }
                if self.places.isEmpty {
                    let list = await ContentClient.shared.offlineFirstPlaces()
                    self.places = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
                }
                if self.tips.isEmpty {
                    let list = await ContentClient.shared.offlineFirstTips()
                    self.tips = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
                }
            }
        }
    }
}
