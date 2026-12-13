import Foundation

struct ContentManifest: Codable, Identifiable, Equatable {
    let id: String
    let appVersion: String
    let contentVersion: String
    let generatedAt: Date
    let cities: [CityPackageSummary]
    let latestArticles: [ArticleSummary]
}

struct CityPackageSummary: Codable, Identifiable, Equatable {
    let id: String
    let cityName: String
    let version: String
    let required: Bool
    let changelog: [String]
}

struct ArticleSummary: Codable, Identifiable, Equatable {
    let id: String
    let slug: String
    let title: String
    let summary: String
    let publishedAt: Date
    let updatedAt: Date
    let tags: [String]
    let offlineCapable: Bool
    let canonicalURL: String?
    let website: String?
    let cityIds: [String]
    let bodyBlocks: [BodyBlock]?
    let images: [ArticleImage]?
    /// ISO date the editor last verified prices, hours and policies in person.
    let lastChecked: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.slug = try container.decode(String.self, forKey: .slug)
        self.title = Self.cleanTitle(try container.decode(String.self, forKey: .title))
        self.summary = Self.cleanSummary(try container.decode(String.self, forKey: .summary))
        self.publishedAt = try container.decode(Date.self, forKey: .publishedAt)
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.offlineCapable = try container.decodeIfPresent(Bool.self, forKey: .offlineCapable) ?? true
        self.canonicalURL = try container.decodeIfPresent(String.self, forKey: .canonicalURL)
        self.website = try container.decodeIfPresent(String.self, forKey: .website)
        self.cityIds = try container.decodeIfPresent([String].self, forKey: .cityIds) ?? []
        self.bodyBlocks = try container.decodeIfPresent([BodyBlock].self, forKey: .bodyBlocks)
        self.images = try container.decodeIfPresent([ArticleImage].self, forKey: .images)
        self.lastChecked = try container.decodeIfPresent(String.self, forKey: .lastChecked)
    }

    /// Removes description text that was accidentally merged into the title by the frontmatter parser.
    private static func cleanTitle(_ raw: String) -> String {
        var title = raw
        // Pattern: "Title"\ndescription: "..." — strip from the first quote+newline or \ndescription: onwards
        if let range = title.range(of: "\"\\ndescription:") {
            title = String(title[..<range.lowerBound])
        }
        if let range = title.range(of: "\ndescription:") {
            title = String(title[..<range.lowerBound])
        }
        // Remove trailing quote
        title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.hasSuffix("\"") {
            title = String(title.dropLast())
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Strips markdown heading markers and cleans up summary text for display.
    private static func cleanSummary(_ raw: String) -> String {
        var summary = raw
        // Remove markdown headers like ## or ###
        summary = summary.replacingOccurrences(of: "^#{1,6}\\s*", with: "", options: .regularExpression)
        // Remove markdown bold/italic markers
        summary = summary.replacingOccurrences(of: "\\*{1,2}([^*]+)\\*{1,2}", with: "$1", options: .regularExpression)
        // Collapse whitespace
        summary = summary.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return summary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

typealias Article = ArticleSummary

struct BodyBlock: Codable, Identifiable, Equatable {
    var id: String { _id ?? "\(type)-\(stableHash)" }
    private let _id: String?
    let type: String
    let value: String?
    let imageID: String?
    let caption: String?
    let annotationSetID: String?
    /// Heading depth for `heading` blocks (2 = section, 3 = subsection).
    let level: Int?
    /// List rows for `list`, `listOrdered` and `table` blocks.
    let items: [String]?

    /// SwiftUI needs a stable identity per block. Hashing the payload keeps
    /// rows from being re-created (and re-typed) on every layout pass.
    private var stableHash: Int {
        var hasher = Hasher()
        hasher.combine(type)
        hasher.combine(value)
        hasher.combine(caption)
        hasher.combine(level)
        hasher.combine(items)
        return hasher.finalize()
    }

    enum CodingKeys: String, CodingKey {
        case _id = "id"
        case type, value, imageID, caption, annotationSetID, level, items
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self._id = try container.decodeIfPresent(String.self, forKey: ._id)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "text"
        self.value = try container.decodeIfPresent(String.self, forKey: .value)
        self.imageID = try container.decodeIfPresent(String.self, forKey: .imageID)
        self.caption = try container.decodeIfPresent(String.self, forKey: .caption)
        self.annotationSetID = try container.decodeIfPresent(String.self, forKey: .annotationSetID)
        self.level = try container.decodeIfPresent(Int.self, forKey: .level)
        self.items = try container.decodeIfPresent([String].self, forKey: .items)
    }

    init(
        id: String? = nil,
        type: String,
        value: String?,
        imageID: String? = nil,
        caption: String? = nil,
        annotationSetID: String? = nil,
        level: Int? = nil,
        items: [String]? = nil
    ) {
        self._id = id
        self.type = type
        self.value = value
        self.imageID = imageID
        self.caption = caption
        self.annotationSetID = annotationSetID
        self.level = level
        self.items = items
    }
}

struct Place: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let nameZh: String?
    let category: String
    let district: String
    let tags: [String]
    let coordinate: Coordinate?
    let address: String
    let hours: String?
    let ticket: String?
    let metro: String?
    let timeNeeded: String?
    let paymentMethods: [String]
    let englishFriendly: Bool?
    let localTips: String?
    let post: String?
    let updatedAt: Date
    let cityId: String
    let media: PlaceMedia?
}

struct PlaceMedia: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let coverImage: String?
}

/// A photograph caption from the bundled article metadata. Image bytes are
/// not downloaded by the app.
struct ArticleImage: Codable, Equatable {
    let src: String
    let alt: String
}

struct Coordinate: Codable, Identifiable, Equatable, Hashable {
    let id: UUID
    let latitude: Double
    let longitude: Double
}

struct Tip: Codable, Identifiable, Equatable {
    let id: String
    let category: String
    let title: String
    let body: String
    let priority: String
    let offlineCapable: Bool
    let updatedAt: Date
    let cityIds: [String]
}

struct ContentListWrapper<T: Codable>: Codable {
    let contentVersion: String
    let items: [T]
}
