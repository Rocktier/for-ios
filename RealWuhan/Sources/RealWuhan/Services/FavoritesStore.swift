import Foundation

struct FavoriteItem: Codable, Identifiable, Equatable {
    let id: String
    let type: FavoriteType
    let title: String
    let summary: String
    let dateSaved: Date

    enum FavoriteType: String, Codable {
        case article, place, tip
    }
}

@MainActor
final class FavoritesStore: ObservableObject {
    static let shared = FavoritesStore()
    @Published private(set) var items: [FavoriteItem] = []

    private let defaults = UserDefaults.standard
    private let key = "favorites_items"

    private init() {
        load()
    }

    func isSaved(_ id: String) -> Bool {
        items.contains { $0.id == id }
    }

    func toggle(_ item: FavoriteItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items.remove(at: index)
        } else {
            items.insert(item, at: 0)
        }
        save()
    }

    func remove(_ id: String) {
        items.removeAll { $0.id == id }
        save()
    }

    var recentItems: [FavoriteItem] {
        Array(items.prefix(5))
    }

    var isEmpty: Bool { items.isEmpty }
    var totalCount: Int { items.count }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([FavoriteItem].self, from: data) else {
            items = []
            return
        }
        items = decoded
    }
}