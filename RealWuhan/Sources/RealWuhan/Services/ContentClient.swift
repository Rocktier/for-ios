import Foundation

actor ContentClient {
    static let shared = ContentClient()

    nonisolated let decoder: JSONDecoder

    init(decoder: JSONDecoder = ContentCoding.makeDecoder()) {
        self.decoder = decoder
    }

    func bootstrapOfflineCacheOnce() {
        guard FileManager.default.fileExists(atPath: FileCacheStore.shared.manifestVersionFile().path) else {
            Task { await FileCacheStore.shared.seedFromBundledManifest() }
            return
        }
    }

    func offlineFirstArticles() async -> [ArticleSummary] {
        if let cached = try? FileCacheStore.shared.loadArticles(), !cached.isEmpty {
            return cached
        }
        return bundledArticles()
    }

    func offlineFirstPlaces() async -> [Place] {
        if let cached = try? FileCacheStore.shared.loadPlaces(), !cached.isEmpty {
            return cached
        }
        return bundledPlaces()
    }

    func offlineFirstTips() async -> [Tip] {
        if let cached = try? FileCacheStore.shared.loadTips(), !cached.isEmpty {
            return cached
        }
        return bundledTips()
    }

    var bundledContentVersion: String {
        contentVersionString(from: bundledManifest()?.contentVersion)
    }

    func bundledManifest() -> ContentManifest? {
        guard let url = latestBundledContentURL(for: "content-manifest") else { return nil }
        let data = try? Data(contentsOf: url)
        return data.flatMap { try? decoder.decode(ContentManifest.self, from: $0) }
    }

    func contentVersionString(from raw: String?) -> String {
        guard let raw else { return "?" }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "?" }
        return trimmed
    }

    func bundledArticles() -> [ArticleSummary] {
        fetchLocalWrapperList("articles.json") ?? []
    }

    func bundledPlaces() -> [Place] {
        fetchLocalWrapperList("places.json") ?? []
    }

    func bundledArticleDetail(slug: String) async -> Article? {
        guard let url = latestBundledContentURL(for: "articles/\(slug)") else { return nil }
        let data = try? Data(contentsOf: url)
        return data.flatMap { try? decoder.decode(Article.self, from: $0) }
    }

    /// Flattened, lower-cased text for in-app search. Body blocks dominate the
    /// result because that is where the practical detail lives.
    func searchText(for slug: String) async -> String? {
        guard let article = await bundledArticleDetail(slug: slug) else { return nil }
        var parts: [String] = [article.title, article.summary]
        parts.append(contentsOf: article.tags)
        for block in article.bodyBlocks ?? [] {
            if let value = block.value { parts.append(value) }
            if let items = block.items { parts.append(contentsOf: items) }
            if let caption = block.caption { parts.append(caption) }
        }
        return parts.joined(separator: " ").lowercased()
    }

    func bundledTips() -> [Tip] {
        fetchLocalWrapperList("tips.json") ?? []
    }

    nonisolated func canonicalURL(for article: ArticleSummary) -> URL? {
        let urlString = article.canonicalURL ?? article.website ?? "https://realwuhan.com/posts/\(article.slug).html"
        return URL(string: urlString)
    }

    nonisolated func latestBundledContentURL(for filename: String) -> URL? {
        // Callers pass either `content-manifest` or `articles.json`, and article
        // bodies as `articles/<slug>`. Normalise before touching the bundle so a
        // name that already carries the extension is not doubled to `.json.json`.
        var name = filename
        if name.hasSuffix(".json") {
            name = String(name.dropLast(".json".count))
        }

        let candidates = (try? FileManager.default.contentsOfDirectory(at: Bundle.main.resourceURL!, includingPropertiesForKeys: nil)) ?? []
        let versioned = candidates
            .filter { $0.hasDirectoryPath && $0.lastPathComponent.hasPrefix("v") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for folder in versioned {
            let url = folder.appendingPathComponent(name).appendingPathExtension("json")
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        // The content folder is copied into the bundle as individual resources,
        // so `articles/<slug>.json` lands at the bundle root as `<slug>.json`.
        if let url = Bundle.main.url(forResource: name, withExtension: "json") {
            return url
        }
        let leaf = (name as NSString).lastPathComponent
        return Bundle.main.url(forResource: leaf, withExtension: "json")
    }

    private func fetchLocalWrapperList<T: Codable>(_ filename: String) -> [T]? {
        guard let url = latestBundledContentURL(for: filename) else { return nil }
        let data = try? Data(contentsOf: url)
        guard let data else { return nil }
        let wrapper = try? decoder.decode(ContentListWrapper<T>.self, from: data)
        return wrapper?.items
    }
}
