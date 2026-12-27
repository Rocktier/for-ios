import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var articles: [ArticleSummary] = []
    @Published var places: [Place] = []
    @Published var tips: [Tip] = []
    @Published var searchText = ""
    @Published private(set) var isIndexingBodies = false

    /// Lower-cased title, summary, tags and full article body per slug. The
    /// body is by far the largest content asset in the app, so leaving it out
    /// of search made most real questions unanswerable.
    private var articleIndex: [String: String] = [:]

    func load() async {
        // 统一走 offlineFirst 兜底读取随包资源，消灭首装冷启 FileCacheStore 未落盘前的搜索空转。
        articles = await ContentClient.shared.offlineFirstArticles()
        places = await ContentClient.shared.offlineFirstPlaces()
        tips = await ContentClient.shared.offlineFirstTips()
        await buildArticleIndex()
    }

    struct SearchResults {
        let articles: [ArticleSummary]
        let places: [Place]
        let tips: [Tip]
    }

    func search(_ query: String) -> SearchResults {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return SearchResults(articles: [], places: [], tips: []) }

        let matchedArticles = articles.filter { article in
            article.title.lowercased().contains(q)
                || article.summary.lowercased().contains(q)
                || article.tags.contains { $0.lowercased().contains(q) }
                || (articleIndex[article.slug]?.contains(q) ?? false)
        }

        let matchedPlaces = places.filter { place in
            place.name.lowercased().contains(q)
                || (place.nameZh?.contains(q) ?? false)
                || place.category.lowercased().contains(q)
                || place.district.lowercased().contains(q)
                || place.tags.contains { $0.lowercased().contains(q) }
                || place.address.lowercased().contains(q)
                || (place.localTips?.lowercased().contains(q) ?? false)
        }

        let matchedTips = tips.filter { tip in
            tip.title.lowercased().contains(q)
                || tip.body.lowercased().contains(q)
                || tip.category.lowercased().contains(q)
        }

        return SearchResults(articles: matchedArticles, places: matchedPlaces, tips: matchedTips)
    }

    /// A short excerpt around the first body match, used as a result preview.
    func excerpt(for article: ArticleSummary, matching query: String) -> String? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty, let body = articleIndex[article.slug] else { return nil }
        guard let range = body.range(of: q) else { return nil }

        let start = body.index(range.lowerBound, offsetBy: -60, limitedBy: body.startIndex) ?? body.startIndex
        let end = body.index(range.upperBound, offsetBy: 90, limitedBy: body.endIndex) ?? body.endIndex
        let slice = body[start..<end]
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "…\(slice)…"
    }

    private func buildArticleIndex() async {
        guard articleIndex.isEmpty else { return }
        isIndexingBodies = true
        defer { isIndexingBodies = false }

        var index: [String: String] = [:]
        for article in articles {
            if let text = await ContentClient.shared.searchText(for: article.slug) {
                index[article.slug] = text
            }
        }
        articleIndex = index
    }
}
