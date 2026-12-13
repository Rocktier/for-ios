import XCTest
@testable import RealWuhan

/// Regression tests for the P0 bugs that were fixed:
/// 1. JSONDecoder must accept both ISO 8601 shapes (with and without
///    fractional seconds), using the same decoder the app ships with
/// 2. BodyBlock must tolerate missing `id` field
/// 3. ArticleSummary must clean corrupted titles
final class ContentDecodingTests: XCTestCase {

    /// Uses the production decoder so a formatter mismatch between app and
    /// tests cannot hide behind a hand-rolled strategy again.
    private static let decoder: JSONDecoder = ContentCoding.makeDecoder()

    // MARK: - Date decoding

    func testProductionDecoderAcceptsFractionalSeconds() throws {
        let json = """
        {"generatedAt": "2026-08-08T04:22:09.815Z"}
        """.data(using: .utf8)!

        struct Probe: Codable { let generatedAt: Date }
        let probe = try Self.decoder.decode(Probe.self, from: json)
        let year = Calendar(identifier: .gregorian).component(.year, from: probe.generatedAt)
        XCTAssertEqual(year, 2026)
    }

    func testProductionDecoderAcceptsPlainSeconds() throws {
        let json = """
        {"generatedAt": "2026-08-08T04:22:09Z"}
        """.data(using: .utf8)!

        struct Probe: Codable { let generatedAt: Date }
        let probe = try Self.decoder.decode(Probe.self, from: json)
        let year = Calendar(identifier: .gregorian).component(.year, from: probe.generatedAt)
        XCTAssertEqual(year, 2026)
    }

    /// The bug that emptied the whole app: fractional-second timestamps in the
    /// bundled package failed to decode, so every list silently became [].
    func testBundledPackageDecodesWithContent() async {
        let articles = await ContentClient.shared.bundledArticles()
        let places = await ContentClient.shared.bundledPlaces()
        let tips = await ContentClient.shared.bundledTips()
        let manifest = await ContentClient.shared.bundledManifest()

        XCTAssertNotNil(manifest, "bundled content-manifest.json failed to decode")
        XCTAssertFalse(articles.isEmpty, "bundled articles.json decoded to zero items")
        XCTAssertFalse(places.isEmpty, "bundled places.json decoded to zero items")
        XCTAssertFalse(tips.isEmpty, "bundled tips.json decoded to zero items")
    }

    /// Resource lookup must find article bodies in both the versioned and the
    /// flattened bundle layouts.
    func testBundledArticleDetailResolves() async {
        let articles = await ContentClient.shared.bundledArticles()
        guard let first = articles.first else {
            return XCTFail("no bundled articles to resolve")
        }
        let detail = await ContentClient.shared.bundledArticleDetail(slug: first.slug)
        XCTAssertNotNil(detail, "article detail for \(first.slug) was not found in the bundle")
        XCTAssertFalse(detail?.bodyBlocks?.isEmpty ?? true, "article detail decoded without body blocks")
    }

    func testManifestDecodesISO8601Dates() throws {
        let json = """
        {
            "id": "test",
            "appVersion": "0.1.0",
            "contentVersion": "20260808",
            "generatedAt": "2026-08-08T04:22:09.815Z",
            "cities": [],
            "latestArticles": []
        }
        """.data(using: .utf8)!

        let manifest = try Self.decoder.decode(ContentManifest.self, from: json)
        XCTAssertEqual(manifest.contentVersion, "20260808")
        XCTAssertEqual(manifest.id, "test")
        // Verify the date was decoded correctly (not a reference date or zero)
        let calendar = Calendar(identifier: .gregorian)
        let year = calendar.component(.year, from: manifest.generatedAt)
        XCTAssertEqual(year, 2026)
    }

    func testArticleSummaryDecodesISO8601Dates() throws {
        let json = """
        {
            "id": "test-article",
            "slug": "test-slug",
            "title": "Test Title",
            "summary": "Test summary",
            "publishedAt": "2026-07-23T00:00:00.000Z",
            "updatedAt": "2026-07-23T00:00:00.000Z",
            "tags": ["test"],
            "offlineCapable": true,
            "cityIds": ["wuhan"]
        }
        """.data(using: .utf8)!

        let article = try Self.decoder.decode(ArticleSummary.self, from: json)
        XCTAssertEqual(article.title, "Test Title")
        let calendar = Calendar(identifier: .gregorian)
        let month = calendar.component(.month, from: article.publishedAt)
        XCTAssertEqual(month, 7)
    }

    // MARK: - BodyBlock without id

    func testBodyBlockDecodesWithoutId() throws {
        let json = """
        {
            "type": "text",
            "value": "Hello world"
        }
        """.data(using: .utf8)!

        let block = try Self.decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.type, "text")
        XCTAssertEqual(block.value, "Hello world")
        // id should be auto-generated, not empty
        XCTAssertFalse(block.id.isEmpty)
    }

    func testBodyBlockDecodesWithId() throws {
        let json = """
        {
            "id": "block-123",
            "type": "text",
            "value": "Hello"
        }
        """.data(using: .utf8)!

        let block = try Self.decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.id, "block-123")
    }

    // MARK: - Title cleaning

    func testArticleSummaryCleansCorruptedTitle() throws {
        let json = """
        {
            "id": "test",
            "slug": "test",
            "title": "3 Days in Wuhan: A Local's Itinerary\\"\\ndescription: \\"The only itinerary you need.",
            "summary": "Test summary",
            "publishedAt": "2026-07-23T00:00:00.000Z",
            "updatedAt": "2026-07-23T00:00:00.000Z",
            "tags": [],
            "offlineCapable": true,
            "cityIds": ["wuhan"]
        }
        """.data(using: .utf8)!

        let article = try Self.decoder.decode(ArticleSummary.self, from: json)
        XCTAssertEqual(article.title, "3 Days in Wuhan: A Local's Itinerary")
    }

    // MARK: - Summary cleaning

    func testArticleSummaryCleansMarkdownHeaders() throws {
        let json = """
        {
            "id": "test",
            "slug": "test",
            "title": "Test",
            "summary": "## Before You Read This Most itineraries are bad.",
            "publishedAt": "2026-07-23T00:00:00.000Z",
            "updatedAt": "2026-07-23T00:00:00.000Z",
            "tags": [],
            "offlineCapable": true,
            "cityIds": ["wuhan"]
        }
        """.data(using: .utf8)!

        let article = try Self.decoder.decode(ArticleSummary.self, from: json)
        XCTAssertFalse(article.summary.contains("##"))
        XCTAssertTrue(article.summary.contains("Before You Read This"))
    }

    // MARK: - Tip decoding

    func testTipDecodesISO8601Date() throws {
        let json = """
        {
            "id": "tip-emergency",
            "category": "safety",
            "title": "Keep emergency numbers",
            "body": "Police 110, ambulance 120, fire 119.",
            "priority": "high",
            "offlineCapable": true,
            "updatedAt": "2026-08-08T04:22:09.815Z",
            "cityIds": ["wuhan"]
        }
        """.data(using: .utf8)!

        let tip = try Self.decoder.decode(Tip.self, from: json)
        XCTAssertEqual(tip.title, "Keep emergency numbers")
        XCTAssertEqual(tip.priority, "high")
    }

    // MARK: - Place decoding

    func testPlaceDecodesWithCoordinate() throws {
        let json = """
        {
            "id": "place-test",
            "name": "Test Museum",
            "category": "museum",
            "district": "Wuchang",
            "tags": ["history"],
            "coordinate": {
                "id": "550E8400-E29B-41D4-A716-446655440000",
                "latitude": 30.5613,
                "longitude": 114.4122
            },
            "address": "123 Test Rd",
            "hours": "09:00-17:00",
            "paymentMethods": ["Cash", "Card"],
            "englishFriendly": true,
            "updatedAt": "2026-08-08T04:22:09.815Z",
            "cityId": "wuhan"
        }
        """.data(using: .utf8)!

        let place = try Self.decoder.decode(Place.self, from: json)
        XCTAssertEqual(place.name, "Test Museum")
        XCTAssertEqual(place.coordinate?.latitude ?? 0, 30.5613, accuracy: 0.0001)
        XCTAssertEqual(place.coordinate?.longitude ?? 0, 114.4122, accuracy: 0.0001)
        XCTAssertTrue(place.englishFriendly == true)
    }
}
