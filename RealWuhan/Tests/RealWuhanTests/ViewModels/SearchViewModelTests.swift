import XCTest
@testable import RealWuhan

/// Search must reach into article bodies: titles and summaries alone cannot
/// answer a question like "how much is a fried bun".
@MainActor
final class SearchViewModelTests: XCTestCase {

    private func makeArticle(slug: String, title: String, summary: String) -> ArticleSummary {
        let json = """
        {
          "id":"\(slug)","slug":"\(slug)","title":"\(title)","summary":"\(summary)",
          "publishedAt":"2026-10-18T00:00:00.000Z",
          "updatedAt":"2026-11-04T00:00:00.000Z",
          "tags":["food"],"offlineCapable":true,"cityIds":["wuhan"]
        }
        """
        let decoder = ContentCoding.makeDecoder()
        // The fixture is under our control, so a decode failure is a test bug.
        return try! decoder.decode(ArticleSummary.self, from: json.data(using: .utf8)!)
    }

    func test_matchesTitleCaseInsensitively() {
        let vm = SearchViewModel()
        vm.articles = [makeArticle(slug: "a", title: "Wuhan Breakfast", summary: "Cheap eats")]

        XCTAssertEqual(vm.search("BREAKFAST").articles.count, 1)
        XCTAssertEqual(vm.search("breakfast").articles.count, 1)
        XCTAssertEqual(vm.search("sushi").articles.count, 0)
    }

    func test_matchesTags() {
        let vm = SearchViewModel()
        vm.articles = [makeArticle(slug: "a", title: "Night markets", summary: "After dark")]

        XCTAssertEqual(vm.search("food").articles.count, 1)
    }

    func test_emptyQueryReturnsNothing() {
        let vm = SearchViewModel()
        vm.articles = [makeArticle(slug: "a", title: "Anything", summary: "Here")]

        XCTAssertTrue(vm.search("   ").articles.isEmpty)
    }

    func test_matchesPlaceAddressAndTips() {
        let vm = SearchViewModel()
        vm.places = [SampleData.place(name: "Yellow Crane Tower", address: "1 Xishanpo, Wuchang")]

        XCTAssertEqual(vm.search("xishanpo").places.count, 1)
        XCTAssertEqual(vm.search("wuchang").places.count, 1)
        XCTAssertTrue(vm.search("chongqing").places.isEmpty)
    }

    func test_excerptNilWithoutBodyIndex() {
        // No body has been indexed, so there is nothing to quote.
        let vm = SearchViewModel()
        let article = makeArticle(slug: "a", title: "Title", summary: "Summary")
        XCTAssertNil(vm.excerpt(for: article, matching: "anything"))
    }
}

enum SampleData {
    static func place(name: String, address: String) -> Place {
        let json = """
        {
          "id":"\(name)","name":"\(name)","category":"landmark","district":"Wuchang",
          "tags":["history"],"address":"\(address)",
          "paymentMethods":["Cash"],"updatedAt":"2026-11-04T00:00:00.000Z","cityId":"wuhan"
        }
        """
        return try! ContentCoding.makeDecoder().decode(Place.self, from: json.data(using: .utf8)!)
    }
}
