import XCTest

/// Launch smoke test for CI: boots the app on an iOS simulator, verifies the
/// five top-level tabs render, walks through them, and opens Settings from the
/// Home toolbar. Screenshots are attached with `.keepAlways` so CI uploads them.
final class SmokeTests: XCTestCase {

    @MainActor
    func testLaunchAndAllTabsRender() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += [
            "-uiTest",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSkipLocationPrompt",
            "-UITestResetStore",
        ]
        app.launch()

        // Places asks for location on first appearance; dismiss the system alert
        // so it cannot swallow tab-bar taps.
        addUIInterruptionMonitor(withDescription: "Location permission") { alert in
            for label in ["Allow While Using App", "Allow Once", "Don't Allow"] {
                if alert.buttons[label].exists {
                    alert.buttons[label].tap()
                    return true
                }
            }
            return false
        }

        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15),
                      "tab bar did not appear after launch")

        let tabs = ["Home", "Stories", "Places", "Survival", "Plan"]
        for label in tabs {
            XCTAssertTrue(app.tabBars.buttons[label].exists, "missing tab: \(label)")
        }

        attachScreenshot("tab-home")

        for label in ["Stories", "Places", "Survival", "Plan"] {
            app.tabBars.buttons[label].tap()
            // Let the tab settle; content loads from the bundled offline package.
            _ = app.tabBars.buttons[label].waitForExistence(timeout: 3)
            attachScreenshot("tab-\(label.lowercased())")
        }

        // The bundle ships 101 stories and 39 places. An empty list means the
        // content package failed to decode or the view never observed its model,
        // so fail loudly instead of shipping a blank app.
        app.tabBars.buttons["Stories"].tap()
        XCTAssertTrue(app.buttons["articleCard"].firstMatch.waitForExistence(timeout: 15),
                      "Stories tab rendered no bundled articles")
        attachScreenshot("stories-content")

        app.tabBars.buttons["Places"].tap()
        XCTAssertTrue(app.buttons["placeCard"].firstMatch.waitForExistence(timeout: 15),
                      "Places tab rendered no bundled places")
        attachScreenshot("places-content")

        app.tabBars.buttons["Home"].tap()
        let settingsButton = app.navigationBars.buttons["Settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 5), "missing Settings toolbar button")
        settingsButton.tap()
        attachScreenshot("settings")
        XCTAssertTrue(app.navigationBars.staticTexts["Settings"].waitForExistence(timeout: 5),
                      "Settings screen did not render")

        app.tabBars.buttons["Home"].tap()
        XCTAssertEqual(app.state, .runningForeground, "app left the foreground during tab walkthrough")
    }

    /// Defect 3: the Places list card animated the press but never pushed.
    /// The `.navigationDestination(item:)` modifier used to sit inside every
    /// card, so 40 registrations fought over one binding and the stack dropped
    /// the request. This test is the only proof that path exists — the code is
    /// SwiftUI-only and nothing else exercises a push.
    @MainActor
    func testPlacesListCardPushesDetail() {
        continueAfterFailure = false
        let app = launchApp()

        app.tabBars.buttons["Places"].tap()
        let card = app.buttons["placeCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "Places list rendered no cards")

        // Nothing else in the app asserts a push, so read the nav bar title
        // first: without a destination the bar still says "Places".
        let fromTitle = app.navigationBars.staticTexts["Places"].exists
        card.tap()

        XCTAssertTrue(app.buttons["place.share"].waitForExistence(timeout: 10),
                      "tapping a place card stayed on the list (fromPlacesTitle=\(fromTitle))")
        attachScreenshot("place-detail-from-list")

        // A pushed stack must carry the detail's own actions, not just a title.
        reveal(app.buttons["place.showToDriver"], in: app)
        XCTAssertTrue(app.buttons["place.showToDriver"].exists,
                      "detail pushed but its show-to-driver action is missing")
    }

    /// Defect 5: "Show to driver" spoke nothing on a muted phone. The audio fix
    /// cannot be heard by a simulator, so the assertion targets the visible
    /// receipt the card now writes back: which string was handed to the
    /// synthesizer, or why the session refused to start.
    @MainActor
    func testTaxiCardShowsSpeechReceipt() {
        continueAfterFailure = false
        let app = launchApp()

        app.tabBars.buttons["Places"].tap()
        XCTAssertTrue(app.buttons["placeCard"].firstMatch.waitForExistence(timeout: 15),
                      "Places list rendered no cards")
        app.buttons["placeCard"].firstMatch.tap()

        let driverButton = app.buttons["place.showToDriver"]
        XCTAssertTrue(driverButton.waitForExistence(timeout: 10),
                      "place detail missing the show-to-driver entry")
        reveal(driverButton, in: app)
        driverButton.tap()

        // A fresh simulator has never been asked to rate, so the first card open
        // would put the StoreKit sheet over the walkthrough and every assertion
        // below it reads the alert instead of the app.
        let phrase = app.buttons["taxi.phrase.请打表"]
        XCTAssertTrue(phrase.waitForExistence(timeout: 10), "taxi card did not present its phrases")
        XCTAssertFalse(app.alerts.firstMatch.exists,
                      "a system sheet is stacked over the driver-facing card")
        // The rating sheet is not reliably an `alerts` element, so the assertion that
        // actually pins this regression is the `isHittable` check below: an overlay is
        // exactly what makes a correctly-placed chip unhittable.
        reveal(phrase, in: app)

        // speak() writes lastSpoken unconditionally, so a receipt that never moved
        // can only mean the tap missed. Name which half: an element that exists but
        // cannot be hit is the card's problem, a hit that writes nothing is wiring.
        // The geometry goes into the assertion text too — a local reader has no
        // xcresulttool, and XCUITest logs a dropped tap only as hit point {-1, -1}.
        let canvas = app.windows.firstMatch.frame.width
        let chipFrame = phrase.frame
        let chipHittable = phrase.isHittable
        XCTAssertTrue(chipHittable,
                      "«请打表» sits at \(chipFrame) on a \(Int(canvas))pt screen but is not hittable")

        let receipt = app.staticTexts["taxi.lastSpoken"]
        XCTAssertTrue(receipt.waitForExistence(timeout: 10),
                      "the taxi card opened without its speech receipt line")
        let before = receipt.label

        attachScreenshot("taxi-card-before-tap")
        phrase.tap()

        // The receipt line is always on screen, so the assertion is on its value
        // moving rather than on some element appearing. That separates "the tap
        // never reached the chip" from "the chip fired and the utterance was
        // dropped", which an existence check cannot tell apart.
        let deadline = Date().addingTimeInterval(10)
        while receipt.label == before && Date() < deadline { usleep(200_000) }
        let after = receipt.label
        if after == before {
            // Two faults look identical from the receipt alone: a tap that never
            // reached the button's action, and an action that ran but left the
            // thread doing the drawing blocked. `Close` lives in the same cover and
            // needs no audio, so whether it still dismisses tells them apart — and
            // it costs nothing, because a dismissed card ends this test either way.
            let close = app.buttons["Close"].firstMatch
            let closeExists = close.exists
            var dismissed = false
            if closeExists {
                close.tap()
                let until = Date().addingTimeInterval(6)
                dismissed = !receipt.exists
                while !dismissed && Date() < until {
                    usleep(200_000)
                    dismissed = !receipt.exists
                }
            }
            XCTFail("tapping «请打表» left the receipt at «\(before)» — chip \(chipFrame) on a "
                    + "\(Int(canvas))pt screen, hittable=\(chipHittable); probe: Close exists="
                    + "\(closeExists) cardDismissed=\(dismissed) (false means the main thread "
                    + "was blocked, not that the tap missed)")
            return
        }
        XCTAssertTrue(after != before,
                      "tapping «请打表» left the receipt at «\(before)» — chip \(chipFrame) on a "
                          + "\(Int(canvas))pt screen, hittable=\(chipHittable)")
        XCTAssertFalse(after.hasPrefix("Audio error"),
                       "the audio session refused to activate: \(after)")
        XCTAssertTrue(after.contains("请打表"),
                      "speech receipt said «\(after)» instead of the tapped phrase")
        attachScreenshot("taxi-speech-receipt")

        // The card maximises brightness so the driver can read it, and restores
        // it on disappear; leaving through the close button must not strand the
        // app in a half-rendered cover.
        app.buttons["Close"].firstMatch.tap()
        XCTAssertEqual(app.state, .runningForeground, "app left the foreground after closing the taxi card")
    }

    /// Two `.sheet` registrations on one view is not something SwiftUI supports, and
    /// the share sheet was the one that won — so "Add to Trip" presented nothing.
    /// The trip is imported through the Plan UI rather than `-UITestSeedTrip`: the seed
    /// hook rewrites the view model's in-memory list on every re-appearance, so it can
    /// rewind the very write this test observes, and a failure cannot tell that rewind
    /// apart from a dead control.
    @MainActor
    func testAddToTripPresentsAndWrites() {
        continueAfterFailure = false
        let app = launchApp()
        importTemplateTrip(app)

        app.tabBars.buttons["Places"].tap()
        let card = app.buttons["placeCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "Places list rendered no cards")
        card.tap()

        let addEntry = app.buttons["place.addToTrip"]
        XCTAssertTrue(addEntry.waitForExistence(timeout: 10), "place detail has no Add to Trip entry")
        reveal(addEntry, in: app)
        addEntry.tap()

        let sheetTitle = app.navigationBars.staticTexts["Add to Trip"]
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 10),
                      "tapping Add to Trip at \(addEntry.frame) presented no sheet")
        attachScreenshot("add-to-trip-sheet")

        let dayRow = app.buttons["addTrip.day"].firstMatch
        XCTAssertTrue(dayRow.waitForExistence(timeout: 10),
                      "the Add to Trip sheet opened but listed no days")
        XCTAssertTrue(dayRow.isHittable, "the first day row at \(dayRow.frame) is not hittable")
        let before = app.staticTexts["addTrip.dayCount"].firstMatch.label
        let beforeCount = Int(before.split(separator: " ").first.map(String.init) ?? "")
        XCTAssertNotNil(beforeCount, "day row did not start with a place count: «\(before)»")
        dayRow.tap()
        if sheetTitle.waitForExistence(timeout: 5) {
            let after = app.staticTexts["addTrip.dayCount"].firstMatch.label
            XCTFail("the sheet stayed open after tapping \(dayRow.frame) — count «\(before)» → «\(after)»")
            return
        }

        addEntry.tap()
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 10),
                      "the sheet would not present a second time")
        let after = app.staticTexts["addTrip.dayCount"].firstMatch.label
        let next = (beforeCount ?? 0) + 1
        let expected = "\(next) place\(next == 1 ? "" : "s")"
        XCTAssertEqual(after, expected,
                       "picking a day left the count at «\(after)» instead of «\(expected)»")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertEqual(app.state, .runningForeground, "app left the foreground after adding a place")
    }

    /// Creates a stored trip the way a traveller does, so the write tests run on the real
    /// persistence path rather than a screenshot fixture.
    @MainActor
    private func importTemplateTrip(_ app: XCUIApplication) {
        app.tabBars.buttons["Plan"].tap()
        let empty = app.staticTexts["No trips yet"]
        XCTAssertTrue(empty.waitForExistence(timeout: 15), "Plan did not open on an empty list")
        let template = app.buttons["plan.template"].firstMatch
        XCTAssertTrue(template.waitForExistence(timeout: 10), "the empty Plan state offers no route to import")
        reveal(template, in: app)
        template.tap()
        // Creating from a template now navigates straight into TripDetailView
        // so double taps cannot create duplicate itineraries; navigate back to
        // verify the saved card in Plan.
        if app.buttons["trip.delete"].waitForExistence(timeout: 10) {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists && back.isHittable { back.tap() }
        }
        let card = app.buttons["tripCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "importing a route left no trip in Plan")
    }

    /// Plan rows carried a `swipeActions` delete that can never fire — the modifier is
    /// List-only and these cards live in a ScrollView — so the shipped app had no way to
    /// remove a trip. Proves the replacement entry both exists and writes the list, on a
    /// trip imported through the Plan UI: the `-UITestSeedTrip` hook re-seeds on every
    /// `loadTrips()`, so it can restore a card that was really deleted.
    @MainActor
    func testImportedTripCanBeDeleted() {
        continueAfterFailure = false
        let app = launchApp()
        importTemplateTrip(app)

        let card = app.buttons["tripCard"].firstMatch
        XCTAssertTrue(card.isHittable, "imported trip card at \(card.frame) is not hittable")
        card.tap()

        let delete = app.buttons["trip.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10), "trip detail has no delete entry")
        delete.tap()

        let confirm = app.buttons["Delete Trip"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "the delete entry asked for nothing")
        attachScreenshot("trip-delete-confirm")
        confirm.tap()

        XCTAssertTrue(app.staticTexts["No trips yet"].waitForExistence(timeout: 15),
                      "delete left the Plan list unchanged — cards="
                        + "\(app.buttons.allElementsBoundByIndex.filter { $0.identifier == "tripCard" }.count) "
                        + "dialogStillUp=\(app.buttons["Delete Trip"].exists) "
                        + "notFound=\(app.staticTexts["Trip not found"].exists) "
                        + "deleteEntry=\(app.buttons["trip.delete"].exists)")
        XCTAssertEqual(app.state, .runningForeground, "app left the foreground after deleting a trip")
    }

    /// The detail's action panel sits below the fold on a 4.7-inch screen and
    /// `tap()` never scrolls, so lift the element into view first.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<3 where !element.isHittable {
            app.swipeUp()
        }
    }

    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-uiTest",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSkipLocationPrompt",
            "-UITestResetStore",
        ]
        app.launch()
        addUIInterruptionMonitor(withDescription: "Location permission") { alert in
            for label in ["Allow While Using App", "Allow Once", "Don't Allow"] {
                if alert.buttons[label].exists {
                    alert.buttons[label].tap()
                    return true
                }
            }
            return false
        }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15),
                      "tab bar did not appear after launch")
        return app
    }

    /// Defects 1–2 as a measurement rather than a guess: nobody can render
    /// 320-point layout from a laptop, so walk every visible string and report
    /// the ones crossing the window edge. This only reproduces the reported
    /// device if CI boots an iPhone SE — see the simulator preference in
    /// `.github/workflows/realwuhan-ci.yml`.
    @MainActor
    func testArticleTextStaysInsideTheWindow() {
        // Collect every offender instead of stopping at the first one.
        continueAfterFailure = true
        let app = launchApp()

        let canvas = app.windows.firstMatch.frame.width
        attachMeasurement(name: "measured-canvas-width",
                          text: "scanned a \(Int(canvas))pt-wide window")

        var offenders: [String] = []
        scanVisibleTexts(in: app, screen: "home", into: &offenders)
        app.swipeUp()
        scanVisibleTexts(in: app, screen: "home-scrolled", into: &offenders)

        app.tabBars.buttons["Stories"].tap()
        XCTAssertTrue(app.buttons["articleCard"].firstMatch.waitForExistence(timeout: 15),
                      "Stories tab rendered no bundled articles")
        scanVisibleTexts(in: app, screen: "stories", into: &offenders)
        app.swipeUp()
        scanVisibleTexts(in: app, screen: "stories-scrolled", into: &offenders)

        // The scans above scrolled the list, and `tap()` never scrolls back, so
        // `firstMatch` may now sit above the viewport. A tap there hits nothing and
        // reads as "detail did not open", which is a broken test rather than a
        // broken app — hittability is what tells the two apart, so check it before
        // tapping and name the frame in both failures.
        let card = app.buttons["articleCard"].firstMatch
        for _ in 0..<3 where !card.isHittable {
            app.swipeDown()
        }
        let cardFrame = card.frame
        XCTAssertTrue(card.isHittable,
                      "first article card is not hittable at \(cardFrame) on a \(Int(canvas))pt screen")
        card.tap()
        XCTAssertTrue(app.staticTexts["article.title"].waitForExistence(timeout: 15),
                      "article detail did not open after tapping \(cardFrame)")
        for step in 0..<3 {
            scanVisibleTexts(in: app, screen: "detail-\(step)", into: &offenders)
            app.swipeUp()
        }

        XCTAssertTrue(offenders.isEmpty,
                      "\(offenders.count) text element(s) overflow the window:\n" + offenders.prefix(15).joined(separator: "\n"))
    }

    /// Horizontal overflow only. Vertically a scrolled list is expected to push
    /// rows off-screen. Table cells and code lines scroll sideways on purpose
    /// and carry the `horizontal-scroll` identifier; anything else wider than
    /// the window is a real layout escape, so it is reported instead of skipped.
    @MainActor
    private func scanVisibleTexts(in app: XCUIApplication, screen: String, into offenders: inout [String]) {
        let window = app.windows.firstMatch.frame
        guard window.width > 0 else { return }
        for element in app.staticTexts.allElementsBoundByIndex.prefix(150) {
            let frame = element.frame
            guard frame.intersects(window) else { continue }
            if frame.maxX > window.maxX + 1 || frame.minX < window.minX - 1 {
                if element.identifier == "horizontal-scroll" { continue }
                let name = element.identifier.isEmpty ? element.label : element.identifier
                offenders.append("\(screen) «\(name.prefix(40))» x \(Int(frame.minX))–\(Int(frame.maxX)) in \(Int(window.width))pt")
            }
        }
        attachScreenshot("overflow-\(screen)")
    }

    @MainActor
    private func scanVisibleImages(in app: XCUIApplication, screen: String, into offenders: inout [String]) {
        let window = app.windows.firstMatch.frame
        guard window.width > 0 else { return }
        for element in app.images.allElementsBoundByIndex.prefix(80) {
            let frame = element.frame
            guard frame.intersects(window), frame.width > 0 else { continue }
            if frame.maxX > window.maxX + 1 || frame.minX < window.minX - 1 {
                let name = element.identifier.isEmpty ? element.label : element.identifier
                offenders.append("\(screen) img «\(name.prefix(40))» x \(Int(frame.minX))–\(Int(frame.maxX)) in \(Int(window.width))pt")
            }
        }
    }

    /// The reported SE overflow came from panorama photos in a specific story.
    /// The generic walk above only opens the first card, so this test searches
    /// for that story and checks its cover, inline images and body against the
    /// window on the narrow simulator.
    @MainActor
    func testWideImageArticleStaysInsideTheWindow() {
        continueAfterFailure = true
        let app = launchApp()
        let window = app.windows.firstMatch.frame
        attachMeasurement(name: "measured-wide-image-canvas-width",
                          text: "scanned a \(Int(window.width))pt-wide window for the wide-image story")

        app.tabBars.buttons["Stories"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Stories search field did not appear")
        if !search.isHittable { app.swipeDown() }
        search.tap()
        search.typeText("Furnace")

        let card = app.buttons["articleCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "searching for Furnace returned no article card")
        let cardFrame = card.frame
        XCTAssertLessThanOrEqual(cardFrame.maxX, window.maxX + 1,
                                 "wide-cover article card overflows: maxX \(Int(cardFrame.maxX)) > \(Int(window.maxX))")
        card.tap()

        let title = app.staticTexts["article.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 15), "wide-image article did not open")
        XCTAssertTrue(title.label.contains("Furnace"), "opened the wrong article: \(title.label)")

        var offenders: [String] = []
        for step in 0..<4 {
            scanVisibleTexts(in: app, screen: "wide-\(step)", into: &offenders)
            scanVisibleImages(in: app, screen: "wide-\(step)", into: &offenders)
            app.swipeUp()
        }

        XCTAssertTrue(offenders.isEmpty,
                      "\(offenders.count) element(s) overflow the window in the wide-image story:\n" + offenders.prefix(15).joined(separator: "\n"))
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// A green overflow scan proves nothing without the width it measured, so the
    /// number is attached next to the screenshots.
    @MainActor
    private func attachMeasurement(name: String, text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
