import Foundation

protocol ArticleRepository {
    func fetchLatestArticles() async throws -> [ArticleSummary]
    func fetchArticleDetail(slug: String) async throws -> Article?
    func offlineFirstArticles() async throws -> [ArticleSummary]
}

struct BundledArticleRepository: ArticleRepository {
    private let client: ContentClient
    private let cache: FileCacheStore

    init(client: ContentClient, cache: FileCacheStore) {
        self.client = client
        self.cache = cache
    }

    func fetchLatestArticles() async throws -> [ArticleSummary] {
        let articles = await client.bundledArticles()
        try? await cache.saveArticles(articles)
        return articles
    }

    func fetchArticleDetail(slug: String) async throws -> Article? {
        await client.bundledArticleDetail(slug: slug)
    }

    func offlineFirstArticles() async throws -> [ArticleSummary] {
        if let cached = try? cache.loadArticles(), !cached.isEmpty {
            return cached
        }
        let articles = await client.bundledArticles()
        // Warm the cache on first offline load so later launches survive without the bundle.
        if !articles.isEmpty {
            try? await cache.saveArticles(articles)
        }
        return articles
    }
}
