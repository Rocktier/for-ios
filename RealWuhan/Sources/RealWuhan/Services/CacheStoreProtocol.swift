import Foundation

protocol CacheStoreProtocol {
    func cacheDirectory() -> URL
    func articlesDirectory() -> URL
    func articleFile(slug: String) -> URL
    func save<T: Codable>(_ value: T, to fileURL: URL) throws
    func load<T: Codable>(_ type: T.Type, from fileURL: URL) throws -> T
    func saveArticles(_ articles: [ArticleSummary]) async throws
    func loadArticle(slug: String) throws -> ArticleSummary?
    func loadArticles() throws -> [ArticleSummary]
    func savePlaces(_ places: [Place]) async throws
    func loadPlaces() throws -> [Place]
    func saveTips(_ tips: [Tip]) async throws
    func loadTips() throws -> [Tip]
    func manifestVersionFile() -> URL
    func seedFromBundledManifest() async
}
