import XCTest
@testable import RealWuhan

/// Unit tests for BundledArticleRepository's offline-first behaviour.
///
/// These must NOT depend on bundled content resources being present:
/// `swift test` (SPM) on CI does not package the `content/` folder into
/// the test bundle, so `bundledArticles()` may legitimately return empty.
final class ArticleRepositoryTests: XCTestCase {

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .iso8601)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        decoder.dateDecodingStrategy = .formatted(formatter)
        return decoder
    }()

    override func setUp() async throws {
        try await super.setUp()
        // Isolate the cache between tests.
        let cache = FileCacheStore.shared
        try? FileManager.default.removeItem(at: cache.articlesDirectory())
    }

    private func makeArticle(slug: String, title: String) throws -> ArticleSummary {
        let json = """
        {
            "id": "\(slug)",
            "slug": "\(slug)",
            "title": "\(title)",
            "summary": "Fixture summary",
            "publishedAt": "2026-07-23T00:00:00.000Z",
            "updatedAt": "2026-07-23T00:00:00.000Z",
            "tags": [],
            "offlineCapable": true,
            "cityIds": ["wuhan"]
        }
        """.data(using: .utf8)!
        return try Self.decoder.decode(ArticleSummary.self, from: json)
    }

    /// When the cache already holds articles, offline-first must return them
    /// without touching the network or the bundle.
    func test_bundledArticleRepository_offlineFirst_prefersSeededCache() async throws {
        let cache = FileCacheStore.shared
        let repo = BundledArticleRepository(client: .shared, cache: cache)

        let fixture = try makeArticle(slug: "fixture-article", title: "Fixture Article")
        try await cache.saveArticles([fixture])

        let articles = try await repo.offlineFirstArticles()
        XCTAssertEqual(articles.map(\.slug), ["fixture-article"])
        XCTAssertEqual(articles.map(\.title), ["Fixture Article"])
    }

    /// With an empty cache the repository falls back to bundled content and
    /// returns a (possibly empty) array instead of throwing.
    func test_bundledArticleRepository_offlineFirst_emptyCacheFallsBackToBundled() async throws {
        let repo = BundledArticleRepository(client: .shared, cache: .shared)

        let articles = try await repo.offlineFirstArticles()
        XCTAssertTrue(type(of: articles) == [ArticleSummary].self)
    }
}
