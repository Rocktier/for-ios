import Foundation

final class FileCacheStore: CacheStoreProtocol, @unchecked Sendable {
    static let shared = FileCacheStore()
    private let fileManager: FileManager
    private let userDefaults: UserDefaults

    // MARK: - Legacy compatibility

    static func cacheDirectory() -> URL { shared.cacheDirectory() }
    static func articlesDirectory() -> URL { shared.articlesDirectory() }
    static func articleFile(slug: String) -> URL { shared.articleFile(slug: slug) }
    static func save<T: Codable>(_ value: T, to fileURL: URL) throws { try shared.save(value, to: fileURL) }
    static func load<T: Codable>(_ type: T.Type, from fileURL: URL) throws -> T { try shared.load(type, from: fileURL) }
    static func saveArticles(_ articles: [ArticleSummary]) async throws { try await shared.saveArticles(articles) }
    static func loadArticle(slug: String) throws -> ArticleSummary? { try shared.loadArticle(slug: slug) }
    static func loadArticles() throws -> [ArticleSummary] { try shared.loadArticles() }
    static func savePlaces(_ places: [Place]) async throws { try await shared.savePlaces(places) }
    static func loadPlaces() throws -> [Place] { try shared.loadPlaces() }
    static func saveTips(_ tips: [Tip]) async throws { try await shared.saveTips(tips) }
    static func loadTips() throws -> [Tip] { try shared.loadTips() }
    static func manifestVersionFile() -> URL { shared.manifestVersionFile() }
    static func seedFromBundledManifest() async { await shared.seedFromBundledManifest() }

    init(
        fileManager: FileManager = .default,
        userDefaults: UserDefaults = .standard
    ) {
        self.fileManager = fileManager
        self.userDefaults = userDefaults
    }

    func cacheDirectory() -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("cache", isDirectory: true)
    }

    func articlesDirectory() -> URL {
        cacheDirectory().appendingPathComponent("articles", isDirectory: true)
    }

    func articleFile(slug: String) -> URL {
        articlesDirectory().appendingPathComponent("\(slug).json")
    }

    func save<T: Codable>(_ value: T, to fileURL: URL) throws {
        try fileManager.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = ContentCoding.makeEncoder()
        let data = try encoder.encode(value)
        try data.write(to: fileURL, options: .atomic)
    }

    func load<T: Codable>(_ type: T.Type, from fileURL: URL) throws -> T {
        let data = try Data(contentsOf: fileURL)
        let decoder = ContentCoding.makeDecoder()
        return try decoder.decode(T.self, from: data)
    }

    func saveArticles(_ articles: [ArticleSummary]) async throws {
        for article in articles {
            try save(article, to: articleFile(slug: article.slug))
        }
    }

    func loadArticle(slug: String) throws -> ArticleSummary? {
        let fileURL = articleFile(slug: slug)
        guard fileManager.fileExists(atPath: fileURL.path) else { return nil }
        return try load(ArticleSummary.self, from: fileURL)
    }

    func loadArticles() throws -> [ArticleSummary] {
        let directory = articlesDirectory()
        guard fileManager.fileExists(atPath: directory.path) else { return [] }
        let urls = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return urls.compactMap { url in
            try? load(ArticleSummary.self, from: url)
        }
    }

    func savePlaces(_ places: [Place]) async throws {
        let fileURL = cacheDirectory().appendingPathComponent("places.json")
        try save(places, to: fileURL)
    }

    func loadPlaces() throws -> [Place] {
        let fileURL = cacheDirectory().appendingPathComponent("places.json")
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        return try load([Place].self, from: fileURL)
    }

    func saveTips(_ tips: [Tip]) async throws {
        let fileURL = cacheDirectory().appendingPathComponent("tips.json")
        try save(tips, to: fileURL)
    }

    func loadTips() throws -> [Tip] {
        let fileURL = cacheDirectory().appendingPathComponent("tips.json")
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        return try load([Tip].self, from: fileURL)
    }

    func manifestVersionFile() -> URL {
        cacheDirectory().appendingPathComponent("bundled-manifest-seeded.json")
    }

    func seedFromBundledManifest() async {
        let manifest = await ContentClient.shared.bundledManifest()
        let contentVersion: String
        if let manifestContentVersion = manifest?.contentVersion {
            contentVersion = manifestContentVersion
        } else {
            contentVersion = await ContentClient.shared.bundledContentVersion
        }
        let packageVersion = manifest?.cities.first?.version
        do {
            // Fix: ensure cache directory exists before writing files
            try fileManager.createDirectory(at: cacheDirectory(), withIntermediateDirectories: true)
            try await saveArticles(await ContentClient.shared.bundledArticles())
            try await savePlaces(await ContentClient.shared.bundledPlaces())
            try await saveTips(await ContentClient.shared.bundledTips())
            try? "{}".write(to: manifestVersionFile(), atomically: true, encoding: .utf8)
            userDefaults.set(contentVersion, forKey: "contentVersion")
            if let packageVersion {
                userDefaults.set(packageVersion, forKey: "packageVersion")
            }
        } catch {
            print("Bundled manifest seed failed: \(error.localizedDescription)")
        }
    }
}
