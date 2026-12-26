import XCTest
@testable import RealWuhan

/// Follow-up coverage for the 2026-12-26 handoff §7.1 fixes: trip undo
/// restore, Wuhan-time sunset model, hospital taxi fixtures, converter
/// defaults and the allergy / hospital / lost SOS phrase split.
@MainActor
final class AuditFollowUpTests: XCTestCase {

    private let defaults = UserDefaults.standard
    private let tripsKey = "trip_plans"

    override func setUp() async throws {
        try await super.setUp()
        defaults.removeObject(forKey: tripsKey)
        TripStore.shared.reloadForTesting()
    }

    override func tearDown() async throws {
        defaults.removeObject(forKey: tripsKey)
        TripStore.shared.reloadForTesting()
        try await super.tearDown()
    }

    // MARK: - TripViewModel.restoreItem

    func test_restoreItem_reinsertsAtOriginalPositionAndRenumbers() throws {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id

        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p1", title: "First")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p2", title: "Middle")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p3", title: "Last")
        let removed = try XCTUnwrap(vm.trips[0].days[0].items.dropFirst().first)
        XCTAssertEqual(removed.title, "Middle")

        vm.removeItemFromDay(tripId: tripId, dayId: dayId, itemId: removed.id)
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.title), ["First", "Last"])

        vm.restoreItem(tripId: tripId, dayId: dayId, item: removed)

        let items = vm.trips[0].days[0].items
        XCTAssertEqual(items.map(\.title), ["First", "Middle", "Last"])
        XCTAssertEqual(items.map(\.order), [0, 1, 2])
        XCTAssertEqual(items[1].id, removed.id)
        XCTAssertEqual(items[1].placeId, "p2")
    }

    func test_restoreItem_keepsOrdersUniqueAfterANewStopWasAdded() throws {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id

        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p1", title: "First")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p2", title: "Middle")
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p3", title: "Last")
        let removed = try XCTUnwrap(vm.trips[0].days[0].items.dropFirst().first)

        vm.removeItemFromDay(tripId: tripId, dayId: dayId, itemId: removed.id)
        // A stop added after the removal must not collide with the restored one.
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p4", title: "New")

        vm.restoreItem(tripId: tripId, dayId: dayId, item: removed)

        let items = vm.trips[0].days[0].items
        XCTAssertEqual(items.count, 4)
        XCTAssertEqual(Set(items.map(\.id)).count, 4, "restored item must not duplicate")
        XCTAssertEqual(items.map(\.order), [0, 1, 2, 3], "orders must be renumbered without collisions")
        XCTAssertEqual(items.filter { $0.id == removed.id }.count, 1)
    }

    func test_restoreItem_duplicateAndUnknownIDsAreNoOps() throws {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id
        vm.addPlaceToDay(tripId: tripId, dayId: dayId, placeId: "p1", title: "First")
        let item = try XCTUnwrap(vm.trips[0].days[0].items.first)

        vm.restoreItem(tripId: tripId, dayId: dayId, item: item)
        vm.restoreItem(tripId: "missing-trip", dayId: dayId, item: item)
        vm.restoreItem(tripId: tripId, dayId: "missing-day", item: item)

        XCTAssertEqual(vm.trips[0].days[0].items.count, 1)
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.order), [0])
    }

    func test_restoreItem_intoEmptyDayAppends() {
        let vm = TripViewModel()
        vm.createTrip(name: "Trip", startDate: date(2026, 12, 1), endDate: date(2026, 12, 1))
        let tripId = vm.trips[0].id
        let dayId = vm.trips[0].days[0].id
        let item = TripItem(id: "saved", placeId: "p1", title: "Saved", note: "", order: 0)

        vm.restoreItem(tripId: tripId, dayId: dayId, item: item)

        XCTAssertEqual(vm.trips[0].days[0].items.map(\.id), ["saved"])
        XCTAssertEqual(vm.trips[0].days[0].items.map(\.order), [0])
    }

    // MARK: - YangtzeSunsetModel (forced Asia/Shanghai CST)

    func test_sunsetModel_alwaysUsesShanghaiTimeZone() {
        XCTAssertEqual(YangtzeSunsetModel.wuhanTimeZone.identifier, "Asia/Shanghai")
        let winter = utcDate(2026, 12, 26, 0, 0)
        XCTAssertEqual(YangtzeSunsetModel.wuhanTimeZone.secondsFromGMT(for: winter), 8 * 3600,
                       "Wuhan stays on CST (UTC+8) year-round")
        XCTAssertEqual(YangtzeSunsetModel.clockString(for: winter), "08:00",
                       "00:00 UTC is 08:00 CST")
    }

    func test_sunsetModel_ignoresForeignCalendarTimeZone() {
        // 2026-12-26 09:30 UTC is 17:30 CST: inside December's Blue Hour
        // (December sunset 17:21 CST, blue hour ends 17:51 CST).
        let instant = utcDate(2026, 12, 26, 9, 30)
        var la = Calendar(identifier: .gregorian)
        la.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!

        let fromUTC = YangtzeSunsetModel.make(date: instant, calendar: utc)
        let fromLA = YangtzeSunsetModel.make(date: instant, calendar: la)

        XCTAssertEqual(fromUTC, fromLA, "caller time zone must not change Wuhan's sky")
        XCTAssertEqual(fromUTC.seasonID, "winter")
        XCTAssertEqual(fromUTC.stage, .blue)
        XCTAssertEqual(fromUTC.phase, 0.65, accuracy: 0.0001)
        XCTAssertEqual(YangtzeSunsetModel.clockString(for: fromUTC.sunset), "17:21")
        XCTAssertEqual(YangtzeSunsetModel.clockString(for: fromUTC.goldenStart), "16:26")
        XCTAssertEqual(YangtzeSunsetModel.clockString(for: fromUTC.blueEnd), "17:51")
        XCTAssertEqual(fromUTC.sunset.timeIntervalSince(utcDate(2026, 12, 26, 9, 21)), 0, accuracy: 0.5,
                       "sunset must be the CST moment, not shifted by the device time zone")
    }

    func test_sunsetModel_usesShanghaiDateAtDayBoundary() {
        // 2026-11-30 16:30 UTC is already 2026-12-01 00:30 in Wuhan.
        let instant = utcDate(2026, 11, 30, 16, 30)
        var la = Calendar(identifier: .gregorian)
        la.timeZone = TimeZone(identifier: "America/Los_Angeles")!

        let model = YangtzeSunsetModel.make(date: instant, calendar: la)

        XCTAssertEqual(YangtzeSunsetModel.clockString(for: instant), "00:30")
        XCTAssertEqual(model.seasonID, "winter", "December in Wuhan, not November in Los Angeles")
        XCTAssertEqual(model.stage, .blue)
        XCTAssertEqual(model.phase, 1, accuracy: 0.0001)
    }

    // MARK: - EmergencyContact.taxiPlace

    func test_emergencyContact_taxiPlaceCarriesChineseNameAndAddress() throws {
        for id in ["wuhan-central", "tongji", "zhongnan"] {
            let contact = try XCTUnwrap(EmergencyContacts.first { $0.id == id })
            let place = try XCTUnwrap(contact.taxiPlace, "\(id) should expose a taxi card")
            XCTAssertEqual(place.id, "emergency-\(id)")
            XCTAssertEqual(place.name, contact.name)
            XCTAssertEqual(place.nameZh, contact.nameZh)
            XCTAssertEqual(place.address, contact.addressZh)
            XCTAssertEqual(place.category, "hospital")
            XCTAssertNil(place.coordinate)
            XCTAssertTrue(TaxiCardView.containsChinese(place.nameZh ?? ""))
            XCTAssertTrue(TaxiCardView.containsChinese(place.address))
        }
    }

    func test_emergencyContact_taxiPlaceIsNilWithoutChineseName() throws {
        for id in ["police", "ambulance", "fire", "traffic", "consular", "city", "us-consulate", "pharmacy-chain"] {
            let contact = try XCTUnwrap(EmergencyContacts.first { $0.id == id })
            XCTAssertNil(contact.taxiPlace, "\(id) has no Chinese name and must not offer a driver card")
        }
    }

    // MARK: - CurrencyConverterViewModel

    func test_currencyConverter_defaultsToLocalCurrencyOrUSD() throws {
        let vm = CurrencyConverterViewModel()
        let selected = try XCTUnwrap(vm.selectedCurrency)
        let localCode = Locale.current.currency?.identifier.uppercased()
        let expectedCode = localCode.flatMap { code in
            Currencies.first { $0.code == code }?.code
        } ?? "USD"
        XCTAssertEqual(selected.code, expectedCode)
        XCTAssertEqual(selected.id, expectedCode.lowercased())
    }

    func test_currencyConverter_convertsCNYWithSelectedRate() throws {
        let vm = CurrencyConverterViewModel()
        let usd = try XCTUnwrap(Currencies.first { $0.code == "USD" })
        vm.selectCurrency(usd)
        vm.cnyAmount = "100"
        vm.convert()
        XCTAssertEqual(vm.selectedCurrency?.id, usd.id)
        XCTAssertEqual(vm.convertedAmount, 100 * usd.rateToCNY, accuracy: 0.0001)
        XCTAssertEqual(vm.cnyFromConverted(vm.convertedAmount), 100, accuracy: 0.0001)
    }

    // MARK: - SOSPhrase split

    func testSOSPhrases_splitAllergyMedicalAndLost() throws {
        let ids = SOSPhrase.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "SOS phrase ids must stay unique")
        // High-risk allergy / medical / lost cards are pinned above taxi and food.
        XCTAssertEqual(Array(ids.prefix(4)), ["allergy-peanut", "allergy-seafood", "hospital", "lost"])

        let allergies = SOSPhrase.all.filter { $0.id.hasPrefix("allergy-") }
        XCTAssertEqual(Set(allergies.map(\.id)), ["allergy-peanut", "allergy-seafood"])
        for phrase in allergies {
            XCTAssertTrue(phrase.english.localizedCaseInsensitiveContains("allergy"))
            XCTAssertTrue(phrase.chinese.contains("过敏"))
            XCTAssertTrue(phrase.spokenChinese.contains("过敏"))
        }

        let hospital = try XCTUnwrap(SOSPhrase.all.first { $0.id == "hospital" })
        let lost = try XCTUnwrap(SOSPhrase.all.first { $0.id == "lost" })
        XCTAssertNotEqual(hospital.chinese, lost.chinese)
        XCTAssertNotEqual(hospital.spokenChinese, lost.spokenChinese)
        XCTAssertTrue(hospital.chinese.contains("医院"))
        XCTAssertFalse(hospital.chinese.contains("迷路"))
        XCTAssertTrue(lost.chinese.contains("迷路"))
        XCTAssertFalse(lost.chinese.contains("医院"))
        XCTAssertTrue(hospital.spokenChinese.contains("医院"))
        XCTAssertFalse(hospital.spokenChinese.contains("迷路"))
        XCTAssertTrue(lost.spokenChinese.contains("迷路"))
        XCTAssertFalse(lost.spokenChinese.contains("医院"))
        XCTAssertTrue(hospital.spokenEnglish.localizedCaseInsensitiveContains("hospital"))
        XCTAssertFalse(hospital.spokenEnglish.localizedCaseInsensitiveContains("lost"))
        XCTAssertTrue(lost.spokenEnglish.localizedCaseInsensitiveContains("lost"))
        XCTAssertFalse(lost.spokenEnglish.localizedCaseInsensitiveContains("hospital"))
        XCTAssertEqual(hospital.icon, "cross.case.fill")
        XCTAssertEqual(lost.icon, "mappin.and.ellipse")
    }

    // MARK: - Helpers

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        return Calendar.current.date(from: components)!
    }

    private func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}
