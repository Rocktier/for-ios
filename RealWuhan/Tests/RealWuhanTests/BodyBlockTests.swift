import XCTest
@testable import RealWuhan

/// Covers the structured body format introduced when articles stopped being a
/// single 20k-character `text` block.
final class BodyBlockTests: XCTestCase {

    private var decoder: JSONDecoder { ContentCoding.makeDecoder() }

    func test_decodesHeadingWithLevel() throws {
        let json = """
        {"type":"heading","value":"How the assembly works","level":2}
        """.data(using: .utf8)!

        let block = try decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.type, "heading")
        XCTAssertEqual(block.level, 2)
        XCTAssertEqual(block.value, "How the assembly works")
    }

    func test_decodesListItems() throws {
        let json = """
        {"type":"list","items":["Hot dry noodles","A 面窝","A bowl of 蛋酒"]}
        """.data(using: .utf8)!

        let block = try decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.type, "list")
        XCTAssertEqual(block.items?.count, 3)
        XCTAssertNil(block.value)
    }

    func test_decodesImageBlockWithCaption() throws {
        let json = """
        {"type":"image","value":"images/slug-img-1.webp","caption":"Breakfast stalls"}
        """.data(using: .utf8)!

        let block = try decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.value, "images/slug-img-1.webp")
        XCTAssertEqual(block.caption, "Breakfast stalls")
    }

    func test_legacyTextBlockStillDecodes() throws {
        // Cached bundles written before the split still have to render.
        let json = """
        {"type":"text","value":"Plain legacy paragraph."}
        """.data(using: .utf8)!

        let block = try decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(block.type, "text")
        XCTAssertNil(block.level)
        XCTAssertNil(block.items)
    }

    func test_idsAreStableAcrossDecodes() throws {
        // A fresh UUID per access would make SwiftUI rebuild every row on each
        // layout pass.
        let json = """
        {"type":"paragraph","value":"Same text."}
        """.data(using: .utf8)!

        let first = try decoder.decode(BodyBlock.self, from: json)
        let second = try decoder.decode(BodyBlock.self, from: json)
        XCTAssertEqual(first.id, second.id)
    }

    func test_articleDecodesLastChecked() throws {
        let json = """
        {
          "id":"a","slug":"a","title":"T","summary":"S",
          "publishedAt":"2026-10-18T00:00:00.000Z",
          "updatedAt":"2026-11-04T00:00:00.000Z",
          "tags":[],"offlineCapable":true,"cityIds":["wuhan"],
          "lastChecked":"2026-11-04",
          "bodyBlocks":[{"type":"paragraph","value":"Body."}]
        }
        """.data(using: .utf8)!

        let article = try decoder.decode(ArticleSummary.self, from: json)
        XCTAssertEqual(article.lastChecked, "2026-11-04")
        XCTAssertEqual(article.bodyBlocks?.count, 1)
    }
}
