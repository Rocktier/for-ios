import XCTest
@testable import RealWuhan

/// Unit tests for the trip planner: TripViewModel CRUD plus TripStore
/// persistence round-trips through UserDefaults.
///
/// TripStore is a singleton backed by the shared UserDefaults, so every test
/// clears the key both before and after to stay isolated from other suites.
@MainActor
final class TripPlannerTests: XCTestCase {

    private let defaults = UserDefaults.standard
    private let key = "trip_plans"

    override func setUp() async throws {
        try await super.setUp()
        defaults.removeObject(forKey: key)
        TripStore.shared.reloadForTesting()
    }

    override func tearDown() async throws {
        defaults.removeObject(forKey: key)
        TripStore.shared.reloadForTesting()
        try await super.tearDown()
    }

    // MARK: - TripViewModel.createTrip

    func test_createTrip_buildsOneDayPerCalendarDay() {
        let vm = TripViewModel()

        let start = date(2026, 12, 1)
        let end = date(2026, 12, 3)
        vm.createTrip(name: "Wuhan Weekend", startDate: start, endDate: end)

        XCTAssertEqual(vm.trips.count, 1)
        let trip = vm.trips[0]
        XCTAssertEqual(trip.name, "Wuhan Weekend")
        XCTAssertEqual(trip.days.count, 3, "three calendar days must produce three TripDay entries")
        let calendar = Calendar.current
        XCTAssertEqual(
            trip.days.map { calendar.startOfDay(for: $0.date) },
            [date(2026, 12, 1), date(2026, 12, 2), date(2026, 12, 3)].map { calendar.startOfDay(for: $0) },
            "each TripDay must land on the corresponding calendar day"
        )
        XCTAssertTrue(trip.days.allSatisfy { $0.items.isEmpty })
    }

    func test_createTrip_sameDayStartAndEnd_producesSingleDay() {
        let vm = TripViewModel()

        vm.createTrip(name: "One Day", startDate: date(2026, 12, 5), endDate: date(2026, 12, 5))

        XCTAssertEqual(vm.trips.count, 1)
        XCTAssertEqual(vm.trips[0].days.count, 1)
    }

    func test_createTrip_trimsName() {
        let vm = TripViewModel()

        vm.createTrip(name: "  Riverside Walk  ", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))

        XCTAssertEqual(vm.trips[0].name, "Riverside Walk")
    }

    // MARK: - addPlaceToDay / removeItemFromDay

    func test_addPlaceToDay_appendsItemWithIncrementingOrder() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 2))
        let dayId = vm.trips[0].days[0].id

        vm.addPlaceToDay(tripId: vm.trips[0].id, dayId: dayId, placeId: "place-east-lake", title: "East Lake")
        vm.addPlaceToDay(tripId: vm.trips[0].id, dayId: dayId, placeId: "place-hubei-museum", title: "Hubei Provincial Museum")

        let items = vm.trips[0].days[0].items
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.map(\.order), [0, 1], "orders must increment in insertion sequence")
        XCTAssertEqual(items.map(\.title), ["East Lake", "Hubei Provincial Museum"])
        XCTAssertEqual(items.map(\.placeId), ["place-east-lake", "place-hubei-museum"])
    }

    func test_addPlaceToDay_onlyAffectsTargetDay() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 2))
        let tripId = vm.trips[0].id
        let dayOne = vm.trips[0].days[0].id
        let dayTwo = vm.trips[0].days[1].id

        vm.addPlaceToDay(tripId: tripId, dayId: dayOne, placeId: "p1", title: "Day One Stop")

        XCTAssertEqual(vm.trips[0].days[0].items.count, 1)
        XCTAssertTrue(vm.trips[0].days[1].items.isEmpty)
        _ = dayTwo
    }

    func test_addPlaceToDay_unknownTripOrDay_isNoOp() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let dayId = vm.trips[0].days[0].id

        vm.addPlaceToDay(tripId: "missing-trip", dayId: dayId, placeId: "p", title: "X")
        vm.addPlaceToDay(tripId: vm.trips[0].id, dayId: "missing-day", placeId: "p", title: "X")

        XCTAssertTrue(vm.trips[0].days[0].items.isEmpty, "bad ids must not create items")
    }

    func test_removeItemFromDay_removesOnlyThatItem() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p1", title: "Keep")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p2", title: "Drop")
        let dropId = vm.trips[0].days[0].items[1].id

        vm.removeItemFromDay(tripId: tripId, dayId: dayId, itemId: dropId)

        let titles = vm.trips[0].days[0].items.map(\.title)
        XCTAssertEqual(titles, ["Keep"])
    }

    // MARK: - updateTripName / deleteTrip

    func test_updateTripName_renamesTrip() {
        let vm = TripViewModel()
        vm.createTrip(name: "Old", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id

        vm.updateTripName(tripId: tripId, name: "New Name")

        XCTAssertEqual(vm.trip(by: tripId)?.name, "New Name")
    }

    func test_deleteTrip_removesTrip() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id

        vm.deleteTrip(tripId)

        XCTAssertTrue(vm.trips.isEmpty)
        XCTAssertNil(vm.trip(by: tripId))
    }

    func test_trip_byUnknownId_returnsNil() {
        let vm = TripViewModel()

        XCTAssertNil(vm.trip(by: "nope"))
    }

    // MARK: - Cross-instance consistency

    func test_twoViewModels_stayInLockstepThroughTheSharedStore() {
        let plan = TripViewModel()
        let detail = TripViewModel()

        plan.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        XCTAssertEqual(detail.trips.map(\.id), plan.trips.map(\.id),
                       "a view model created before the trip must see it appear")

        let tripId = plan.trips[0].id
        let dayId = plan.trips[0].days[0].id
        detail.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "place-east-lake", title: "East Lake")
        XCTAssertEqual(plan.trips[0].days[0].items.map(\.title), ["East Lake"],
                       "adding from the place detail must show up in the plan view model")

        detail.deleteTrip(tripId)
        XCTAssertTrue(plan.trips.isEmpty,
                      "deleting through one view model must clear the other, not leave a stale copy")
    }

    // MARK: - TripStore persistence

    func test_tripStore_saveThenLoad_roundTripsThroughUserDefaults() {
        let store = TripStore.shared
        let trip = Trip(
            id: "trip-1",
            name: "Persisted",
            startDate: date(2026, 12, 1),
            endDate: date(2026, 12, 2),
            days: [
                TripDay(id: "day-1", date: date(2026, 12, 1), items: []),
                TripDay(id: "day-2", date: date(2026, 12, 2), items: [
                    TripItem(id: "item-1", placeId: "place-east-lake", title: "East Lake", note: "bring water", order: 0),
                ]),
            ]
        )

        store.save(trip)
        TripStore.shared.reloadForTesting()

        let loaded = TripStore.shared.trips
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0], trip, "decoded trip must equal the saved trip")
        XCTAssertEqual(loaded[0].days[1].items[0].note, "bring water")
    }

    func test_tripStore_delete_removesPersistedTrip() {
        let store = TripStore.shared
        let trip = Trip(id: "trip-2", name: "Gone", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1), days: [])
        store.save(trip)

        store.delete("trip-2")
        TripStore.shared.reloadForTesting()

        XCTAssertTrue(TripStore.shared.trips.isEmpty)
        XCTAssertTrue(TripStore.shared.isEmpty, "deleted trip must be gone after reload")
    }

    func test_tripStore_corruptData_fallsBackToEmpty() {
        defaults.set(Data("not json".utf8), forKey: key)
        TripStore.shared.reloadForTesting()

        XCTAssertTrue(TripStore.shared.trips.isEmpty, "undecodable data must yield an empty list, not a crash")
    }

    // MARK: - helpers

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        return Calendar.current.date(from: components)!
    }
}
