import XCTest
@testable import RealWuhan

final class TripExporterTests: XCTestCase {

    private func date(_ iso: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.date(from: iso)!
    }

    private func trip(days: [TripDay]) -> Trip {
        Trip(id: "t1", name: "Three Days in Wuhan", startDate: date("2026-12-05"), endDate: date("2026-12-07"), days: days)
    }

    func test_includesTitleAndRange() {
        let text = TripExporter.markdown(for: trip(days: []))
        XCTAssertTrue(text.contains("# Three Days in Wuhan"))
        XCTAssertTrue(text.contains("Dec 5, 2026 – Dec 7, 2026"))
    }

    func test_numbersItemsInPlanOrder() {
        let day = TripDay(id: "d1", date: date("2026-12-05"), items: [
            TripItem(id: "i2", placeId: "p2", title: "Hubei Provincial Museum", note: "", order: 1),
            TripItem(id: "i1", placeId: "p1", title: "Yellow Crane Tower", note: "Go early", order: 0),
        ])

        let text = TripExporter.markdown(for: trip(days: [day]))

        // `order` wins over array position.
        XCTAssertTrue(text.contains("1. Yellow Crane Tower"))
        XCTAssertTrue(text.contains("2. Hubei Provincial Museum"))
        XCTAssertTrue(text.contains("   Go early"))
    }

    func test_emptyDaySaysSoInsteadOfRenderingNothing() {
        let day = TripDay(id: "d1", date: date("2026-12-05"), items: [])
        let text = TripExporter.markdown(for: trip(days: [day]))
        XCTAssertTrue(text.contains("_Nothing planned yet._"))
    }

    func test_singleDayTripCollapsesRange() {
        let sameDay = Trip(
            id: "t2",
            name: "Day Trip",
            startDate: date("2026-12-05"),
            endDate: date("2026-12-05"),
            days: []
        )
        let text = TripExporter.markdown(for: sameDay)
        XCTAssertTrue(text.contains("Dec 5, 2026"))
        XCTAssertFalse(text.contains("–"))
    }

    func test_daysAreNumberedInOrder() {
        let days = [
            TripDay(id: "d1", date: date("2026-12-05"), items: []),
            TripDay(id: "d2", date: date("2026-12-06"), items: []),
        ]
        let text = TripExporter.markdown(for: trip(days: days))
        XCTAssertTrue(text.contains("## Day 1 · Sat, Dec 5"))
        XCTAssertTrue(text.contains("## Day 2 · Sun, Dec 6"))
    }
}

@MainActor
final class FavoritesStoreTests: XCTestCase {

    private let defaults = UserDefaults.standard

    override func setUp() async throws {
        try await super.setUp()
        for item in FavoritesStore.shared.items {
            FavoritesStore.shared.remove(item.id)
        }
    }

    override func tearDown() async throws {
        for item in FavoritesStore.shared.items {
            FavoritesStore.shared.remove(item.id)
        }
        defaults.removeObject(forKey: "favorites_items")
        try await super.tearDown()
    }

    private func item(_ id: String) -> FavoriteItem {
        FavoriteItem(id: id, type: .article, title: "Title", summary: "Summary", dateSaved: Date())
    }

    func test_toggleAddsThenRemoves() {
        let store = FavoritesStore.shared
        XCTAssertFalse(store.isSaved("a1"))

        store.toggle(item("a1"))
        XCTAssertTrue(store.isSaved("a1"))

        store.toggle(item("a1"))
        XCTAssertFalse(store.isSaved("a1"))
    }

    func test_mostRecentComesFirst() {
        let store = FavoritesStore.shared
        store.toggle(item("first"))
        store.toggle(item("second"))

        XCTAssertEqual(store.items.first?.id, "second")
    }

    func test_removeOnlyTargetsOneItem() {
        let store = FavoritesStore.shared
        store.toggle(item("keep"))
        store.toggle(item("drop"))

        store.remove("drop")

        XCTAssertTrue(store.isSaved("keep"))
        XCTAssertFalse(store.isSaved("drop"))
        XCTAssertEqual(store.items.count, 1)
    }
}
