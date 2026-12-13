import Foundation

/// Maps a place's associated article slug to the first bundled photograph.
///
/// Place data carries a `post` slug but no image of its own, while every
/// bundled article already ships a WebP cover. Resolving the two at runtime
/// adds no image bytes to the app and keeps the Places UI from looking like a
/// plain text list. The index is built once from the offline cache / bundle.
@MainActor
final class PlaceCoverResolver: ObservableObject {
    static let shared = PlaceCoverResolver()

    @Published private(set) var covers: [String: String] = [:]

    private var loaded = false

    func loadIfNeeded() async {
        guard !loaded else { return }
        loaded = true
        let articles = await ContentClient.shared.offlineFirstArticles()
        var index: [String: String] = [:]
        for article in articles {
            guard let path = article.images?.first?.src, !path.isEmpty else { continue }
            index[article.slug] = path
        }
        covers = index
    }

    /// Synchronous lookup so it can be used from view body rendering.
    func coverPath(for place: Place) -> String? {
        guard let slug = place.post else { return nil }
        return covers[slug]
    }
}
