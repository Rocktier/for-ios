import XCTest
import CoreLocation
@testable import RealWuhan

/// 1.2/1.3 极致亮点与安全修复单元测试（StallOrderBuilder / TravelerCardStore / OfflineBearing / Trip 优化）。
@MainActor
final class BreakthroughTests: XCTestCase {

    private let defaults = UserDefaults.standard
    private let tripsKey = "trip_plans"
    private let profileKey = "realwuhan.traveler.test.profile"

    override func setUp() async throws {
        try await super.setUp()
        defaults.removeObject(forKey: tripsKey)
        defaults.removeObject(forKey: profileKey)
        TripStore.shared.reloadForTesting()
    }

    override func tearDown() async throws {
        defaults.removeObject(forKey: tripsKey)
        defaults.removeObject(forKey: profileKey)
        TripStore.shared.reloadForTesting()
        try await super.tearDown()
    }

    func test_stallOrderBuilder_extractsChineseAndBuildsNaturalSpeech() {
        XCTAssertEqual(StallOrderBuilder.extractChineseDishName(from: "Hot Dry Noodles (热干面)"), "热干面")
        XCTAssertEqual(StallOrderBuilder.extractChineseDishName(from: "Three-Delicacy Doupi（三鲜豆皮）"), "三鲜豆皮")
        XCTAssertEqual(StallOrderBuilder.extractChineseDishName(from: "Plain English Dish"), "Plain English Dish")
        XCTAssertEqual(StallOrderBuilder.extractEnglishDishName(from: "Hot Dry Noodles (热干面)"), "Hot Dry Noodles")

        let built = StallOrderBuilder.buildSpeechAndCard(
            dishZh: "热干面",
            dishEn: "Hot Dry Noodles",
            quantity: 2,
            modifiers: [.takeaway, .noCilantro, .mildSpicy]
        )
        XCTAssertEqual(built.chinese, "老板，来 2 份热干面，微辣，不要香菜，打包带走，谢谢！")
        XCTAssertTrue(built.english.contains("2 × Hot Dry Noodles"))
        XCTAssertTrue(built.english.contains("Mild spicy"))
        XCTAssertTrue(built.english.contains("No cilantro"))
        XCTAssertTrue(built.english.contains("Takeaway"))
    }

    func test_travelerCardStore_roundTripsAndBuildsHotelTaxiPlace() {
        let store = TravelerCardStore(defaults: defaults, storageKey: profileKey)
        var profile = TravelerProfile()
        profile.hotelNameZh = "武汉江滩酒店"
        profile.hotelAddressZh = "江岸区沿江大道100号"
        profile.hotelNameEn = "Wuhan Riverfront Hotel"
        profile.customAllergyZh = "我对坚果严重过敏"
        profile.customAllergyEn = "Severe nut allergy"
        store.save(profile)

        let reloaded = TravelerCardStore(defaults: defaults, storageKey: profileKey)
        XCTAssertEqual(reloaded.profile, profile)
        let taxi = reloaded.profile.hotelTaxiPlace
        XCTAssertEqual(taxi?.nameZh, "武汉江滩酒店")
        XCTAssertEqual(taxi?.address, "江岸区沿江大道100号")
        XCTAssertTrue(reloaded.profile.hasCustomAllergy)
    }

    func test_offlineBearing_anglesAndRiverCrossing() {
        let wuchang = CLLocationCoordinate2D(latitude: 30.544, longitude: 114.302)
        let north = CLLocationCoordinate2D(latitude: 30.644, longitude: 114.302)
        let east = CLLocationCoordinate2D(latitude: 30.544, longitude: 114.402)

        XCTAssertEqual(OfflineBearing.bearingDegrees(from: wuchang, to: north), 0, accuracy: 1.0)
        XCTAssertEqual(OfflineBearing.bearingDegrees(from: wuchang, to: east), 90, accuracy: 1.0)
        XCTAssertEqual(OfflineBearing.cardinalDirection(for: 355), "N")
        XCTAssertEqual(OfflineBearing.cardinalDirection(for: 315), "NW")
        XCTAssertEqual(OfflineBearing.relativeAngle(bearing: 10, heading: 350), 20, accuracy: 0.01)

        let pWuchang = makePlace(id: "p1", district: "Wuchang", lat: 30.544, lon: 114.302)
        let pHankou = makePlace(id: "p2", district: "Jiang'an", lat: 30.592, lon: 114.285)
        XCTAssertTrue(OfflineBearing.crossesRiver(from: pWuchang, to: pHankou))
    }

    func test_currencyConverter_bidirectionalSwapAndQuickAmounts() throws {
        let vm = CurrencyConverterViewModel()
        let usd = try XCTUnwrap(Currencies.first { $0.code == "USD" })
        vm.selectCurrency(usd)
        vm.applyQuickAmount(100)
        XCTAssertEqual(vm.convertedAmount, 100 * usd.rateToCNY, accuracy: 0.001)

        vm.swapDirection()
        vm.cnyAmount = "14"
        vm.convert()
        XCTAssertEqual(vm.convertedAmount, 100.0, accuracy: 0.01)
    }

    func test_tripViewModel_noteMoveAndNearestNeighborOptimize() throws {
        let vm = TripViewModel()
        let dayDate = Date()
        vm.createTrip(name: "Walk", startDate: dayDate, endDate: dayDate)
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id

        let pA = makePlace(id: "a", district: "Wuchang", lat: 30.540, lon: 114.300)
        let pFar = makePlace(id: "far", district: "Jiang'an", lat: 30.620, lon: 114.380)
        let pNear = makePlace(id: "near", district: "Wuchang", lat: 30.545, lon: 114.305)

        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: pA.id, title: "Start")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: pFar.id, title: "Far")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: pNear.id, title: "Near")

        let firstItem = try XCTUnwrap(vm.trips[0].days[0].items.first)
        vm.updateItemNote(tripId: tripId, dayId: dayId, itemId: firstItem.id, note: "Arrive 8am")
        XCTAssertEqual(vm.trips[0].days[0].items.first?.note, "Arrive 8am")

        let previous = vm.optimizeDayOrder(tripId: tripId, dayId: dayId, places: [pA, pFar, pNear])
        XCTAssertNotNil(previous)
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.placeId), ["a", "near", "far"])

        vm.restoreDayOrder(tripId: tripId, dayId: dayId, items: try XCTUnwrap(previous))
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.placeId), ["a", "far", "near"])

        let nearId = vm.trips[0].days[0].items[2].id
        vm.moveItem(tripId: tripId, dayId: dayId, itemId: nearId, delta: -1)
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.placeId), ["a", "near", "far"])
    }

    private func makePlace(id: String, district: String, lat: Double, lon: Double) -> Place {
        Place(
            id: id,
            name: id,
            nameZh: nil,
            category: "landmark",
            district: district,
            tags: [],
            coordinate: Coordinate(id: UUID(), latitude: lat, longitude: lon),
            address: "Test Road",
            hours: nil,
            ticket: nil,
            metro: nil,
            timeNeeded: nil,
            paymentMethods: [],
            englishFriendly: nil,
            localTips: nil,
            post: nil,
            updatedAt: Date(timeIntervalSince1970: 0),
            cityId: "wuhan",
            media: nil
        )
    }
}
