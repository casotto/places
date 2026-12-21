import XCTest

/// The main flows, on the list built into the app. No network is needed: every
/// launch is forced offline with a throwaway cache and a fixed position.
final class PlacesFlowTests: XCTestCase {
    private let lights = "nyc-christmas-lights"

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTestReset", "YES", "-syncForceOffline", "YES", "-disableAnimations", "YES",
            "-userLocation", "40.7527,-73.9772",
        ] + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testSeedListShowsOfflineWithDistances() {
        let app = launch()
        XCTAssertTrue(element(app, A11y.panelTitle).waitForExistence(timeout: 15))
        XCTAssertEqual(element(app, A11y.panelTitle).label, "NYC Christmas Lights Walk")
        XCTAssertEqual(element(app, A11y.panelSummary).label, "13 stops · 2.5 mi · 2 h")
        let status = element(app, A11y.syncStatus)
        expectation(for: NSPredicate(format: "label == %@", "Offline"), evaluatedWith: status)
        waitForExpectations(timeout: 10)
        let first = element(app, A11y.row(lights, "stop-01"))
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.label.contains("Macy's Herald Square"))
        XCTAssertTrue(first.label.contains("1.0 km"), "row should show the distance from the fixed position: \(first.label)")
    }

    func testOpenPlaceThenNextStopThenBack() {
        let app = launch()
        let row = element(app, A11y.row(lights, "stop-03"))
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.tap()
        let name = element(app, A11y.detailName)
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.label, "NY Public Library")
        XCTAssertEqual(element(app, A11y.detailNote).label, "Free. The lions wear wreaths")
        XCTAssertTrue(element(app, A11y.detailPhoto).exists)
        XCTAssertTrue(element(app, A11y.detailDirections).exists)

        let next = element(app, A11y.detailNext)
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        for _ in 0..<4 where !next.isHittable { app.swipeUp() }
        XCTAssertTrue(next.isHittable, "the next-stop button never came on screen")
        next.tap()
        expectation(for: NSPredicate(format: "label == %@", "Bryant Park Village"), evaluatedWith: name)
        waitForExpectations(timeout: 5)

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(element(app, A11y.panelTitle).waitForExistence(timeout: 5))
    }

    func testNearestFirstPutsTheClosestStopOnTop() {
        let app = launch()
        XCTAssertTrue(element(app, A11y.row(lights, "stop-01")).waitForExistence(timeout: 15))
        app.buttons["Nearest first"].firstMatch.tap()
        // From Grand Central the library (stop 3) is the closest stop.
        let closest = element(app, A11y.row(lights, "stop-03"))
        let first = element(app, A11y.row(lights, "stop-01"))
        XCTAssertTrue(closest.waitForExistence(timeout: 5))
        expectation(for: NSPredicate { _, _ in
            !first.exists || closest.frame.minY < first.frame.minY
        }, evaluatedWith: nil)
        waitForExpectations(timeout: 5)
    }

    func testHidingTheListEmptiesThePanel() {
        let app = launch()
        let chip = element(app, A11y.listChip(lights))
        XCTAssertTrue(chip.waitForExistence(timeout: 15))
        chip.tap()
        XCTAssertTrue(element(app, A11y.emptyState).waitForExistence(timeout: 5))
        chip.tap()
        XCTAssertTrue(element(app, A11y.row(lights, "stop-01")).waitForExistence(timeout: 5))
    }

    func testSettingsRefusesAPublicHttpAddress() {
        let app = launch()
        let settings = element(app, A11y.settingsButton)
        XCTAssertTrue(settings.waitForExistence(timeout: 15))
        settings.tap()
        let field = app.textFields[A11y.settingsServerField]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        field.typeText("http://example.com\n")
        app.buttons[A11y.settingsServerSave].firstMatch.tap()
        let note = element(app, A11y.settingsServerNote)
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertTrue(note.label.hasPrefix("Use an https address"), note.label)
    }
}

/// Pulls from the real tower over the home network. Run with Tools/live-test.sh;
/// it needs the Mac on the same network as the tower.
final class PlacesLiveTowerTests: XCTestCase {
    func testEmptyAppPullsTheListsFromTheTower() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestReset", "YES", "-noSeed", "YES", "-disableAnimations", "YES"]
        app.launch()
        let row = app.descendants(matching: .any)[A11y.row("nyc-christmas-lights", "stop-01")].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30), "the list never arrived from the tower")
        let status = app.descendants(matching: .any)[A11y.syncStatus].firstMatch
        XCTAssertTrue(status.label.hasPrefix("Synced"), status.label)
    }
}
