import Foundation

/// The bundled place data stores machine categories (`food-street`,
/// `historic-street`, `music-venue`). `.capitalized` renders those with their
/// hyphen intact, so every surface that shows a category goes through here.
enum PlaceCategory {
    private static let labels: [String: String] = [
        "museum": "Museums",
        "park": "Parks",
        "food-street": "Food Streets",
        "landmark": "Landmarks",
        "neighborhood": "Neighborhoods",
        "temple": "Temples",
        "shopping": "Shopping",
        "historic-street": "Historic Streets",
        "market": "Markets",
        "hospital": "Hospitals",
        "hotel": "Hotels",
        "district": "Districts",
        "campus": "Campuses",
        "music-venue": "Music Venues",
    ]

    /// Human label for filter chips and detail headers.
    static func displayName(_ raw: String) -> String {
        let key = raw.lowercased()
        if let label = labels[key] { return label }
        return key
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .map { $0.capitalized }
            .joined(separator: " ")
    }
}
