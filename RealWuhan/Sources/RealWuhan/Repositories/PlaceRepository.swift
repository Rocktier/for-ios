import Foundation

protocol PlaceRepository {
    func fetchPlaces() async throws -> [Place]
    func offlineFirstPlaces() async throws -> [Place]
}

struct BundledPlaceRepository: PlaceRepository {
    private let client: ContentClient
    private let cache: FileCacheStore

    init(client: ContentClient, cache: FileCacheStore) {
        self.client = client
        self.cache = cache
    }

    func fetchPlaces() async throws -> [Place] {
        let places = await client.bundledPlaces()
        try? await cache.savePlaces(places)
        return places
    }

    func offlineFirstPlaces() async throws -> [Place] {
        if let cached = try? cache.loadPlaces(), !cached.isEmpty {
            return cached
        }
        return await client.bundledPlaces()
    }
}
