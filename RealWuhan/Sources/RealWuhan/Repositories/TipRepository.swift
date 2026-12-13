import Foundation

protocol TipRepository {
    func fetchTips() async throws -> [Tip]
    func offlineFirstTips() async throws -> [Tip]
}

struct BundledTipRepository: TipRepository {
    private let client: ContentClient
    private let cache: FileCacheStore

    init(client: ContentClient, cache: FileCacheStore) {
        self.client = client
        self.cache = cache
    }

    func fetchTips() async throws -> [Tip] {
        let tips = await client.bundledTips()
        try? await cache.saveTips(tips)
        return tips
    }

    func offlineFirstTips() async throws -> [Tip] {
        if let cached = try? cache.loadTips(), !cached.isEmpty {
            return cached
        }
        return await client.bundledTips()
    }
}
