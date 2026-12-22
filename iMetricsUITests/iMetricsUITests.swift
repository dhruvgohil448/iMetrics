
import XCTest

final class iMetricsUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testUnavailableInspection() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()

        #if DEBUG
        XCTAssertTrue(app.staticTexts["Inspect this iPhone"].waitForExistence(timeout: 5))
        #else
        XCTAssertTrue(app.staticTexts["Inspections unavailable"].waitForExistence(timeout: 5))
        #endif
        XCTAssertFalse(app.buttons["Start Test"].exists)
    }

    #if DEBUG && targetEnvironment(simulator)
    private func startPilot() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("New inspection", app)
        tap("I have permission", app)
        return app
    }

    private func tap(_ title: String, _ app: XCUIApplication) {
        let button = app.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 6), title)
        button.tap()
    }

    func testWelcomeAndMotion() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launchEnvironment["IMETRICS_TOUR"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts["Welcome to iMetrics"].waitForExistence(timeout: 5))
        capture("Welcome", app)
        tap("Continue", app)
        tap("Continue", app)
        tap("Get started", app)
        tap("New inspection", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        app.swipeUp()
        tap("Motion sensors", app)
        XCTAssertTrue(app.staticTexts["Sensor unavailable on this device"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Start measurement"].exists)
        tap("Done", app)
    }

    func testInterruptedColor() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Display colors", app)
        tap("Show gray", app)
        XCTAssertTrue(app.descendants(matching: .any)["Close gray pattern"].firstMatch.waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        tap("Display colors", app)
        let gray = app.buttons["Show gray"]
        XCTAssertTrue(gray.waitForExistence(timeout: 6))
        XCTAssertEqual(gray.value as? String, "Interrupted")
    }

    func testColorReview() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Display colors", app)
        XCTAssertTrue(app.buttons["Show white"].waitForExistence(timeout: 6))
        capture("Display", app)
        tap("Show white", app)
        let pattern = app.descendants(matching: .any)["Close white pattern"].firstMatch
        XCTAssertTrue(pattern.waitForExistence(timeout: 6))
        pattern.tap()
        tap("Lines or flicker", app)
        tap("Done", app)
        tap("Display colors", app)
        let white = app.buttons["Show white"]
        XCTAssertTrue(white.waitForExistence(timeout: 6))
        XCTAssertEqual(white.value as? String, "Lines or flicker")
    }

    func testDeviceProfile() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Device profile", app)
        XCTAssertTrue(app.navigationBars["Device profile"].waitForExistence(timeout: 6))
        let picker = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Compare model")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 6))
        picker.tap()
        tap("iPhone 16 Pro", app)
        let biometrics = app.descendants(matching: .any)["profile-biometry"].firstMatch
        XCTAssertTrue(biometrics.waitForExistence(timeout: 6))
        capture("DeviceProfile", app)
        XCTAssertEqual(biometrics.value as? String, "Face ID")
        tap("Done", app)
        XCTAssertTrue(app.buttons["New inspection"].waitForExistence(timeout: 6))
    }

    func testPlanAndDeviceDetails() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("New inspection", app)
        tap("Device & purchase details", app)
        XCTAssertTrue(app.navigationBars["Device details"].waitForExistence(timeout: 6))
        capture("Device", app)
        tap("Done", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        XCTAssertTrue(app.buttons["Guided checks"].waitForExistence(timeout: 6))
        XCTAssertLessThan(app.buttons["Stop for safety"].frame.maxY, app.buttons["Inspect"].frame.minY)
        capture("Overview", app)
        app.swipeUp()
        tap("Review inspection plan", app)
        XCTAssertTrue(app.navigationBars["Inspection plan"].waitForExistence(timeout: 6))
        tap("Outside plan", app)
        XCTAssertTrue(app.staticTexts["Repair declaration"].waitForExistence(timeout: 6))
        tap("Done", app)
    }

    func testGuidedObservation() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Guided checks", app)
        XCTAssertTrue(app.navigationBars["Guided checks"].waitForExistence(timeout: 6))
        capture("Guides", app)
        app.staticTexts["Model / OS"].firstMatch.tap()
        tap("Mismatch", app)
        tap("Done", app)
        XCTAssertTrue(app.staticTexts["ID-01 · Mismatch"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("View results", app)
        XCTAssertTrue(app.staticTexts["ID-01 · Mismatch"].waitForExistence(timeout: 6))
    }

    func testArchivePilot() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Skip touch check", app)
        XCTAssertTrue(app.staticTexts["Pause before payment"].waitForExistence(timeout: 6))
        app.buttons["Home"].tap()
        tap("Archive inspection", app)
        tap("Archive and finish", app)
        XCTAssertTrue(app.buttons["New inspection"].waitForExistence(timeout: 6))
        app.buttons["Reports"].tap()
        XCTAssertTrue(app.staticTexts["Quick inspection"].waitForExistence(timeout: 6))
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func testDarkSafetyStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launchEnvironment["IMETRICS_DARK_TEST"] = "1"
        app.launch()
        tap("New inspection", app)
        tap("I have permission", app)
        tap("Stop for safety", app)
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 6))
        capture("DarkStop", app)
    }

    func testSafetyStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["New inspection"].waitForExistence(timeout: 6))
        capture("Home", app)
        tap("New inspection", app)
        capture("Setup", app)
        tap("I have permission", app)
        capture("Safety", app)
        tap("Stop for safety", app)
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Start touch check"].exists)
        capture("Stop", app)
        app.swipeUp()
        let lastAction = app.buttons["Review inspection plan"]
        XCTAssertTrue(lastAction.isHittable)
        XCTAssertLessThan(lastAction.frame.maxY, app.buttons["Inspect"].frame.minY)
        capture("StopScrolled", app)
    }

    func testSampleAndPreview() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Start touch check", app)
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 6))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.54, dy: 0.51)).tap()
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts["Interrupted · 1/112 cells · Unverified"].waitForExistence(timeout: 6))
        app.swipeUp()
        tap("Preview development PDF", app)
        tap("Done", app)
    }

    func testResumePilot() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Start touch check", app)
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts["Interrupted · 0/112 cells · Unverified"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        tap("Skip touch check", app)
        XCTAssertTrue(app.staticTexts["Skipped by user · 0/112 cells · Unverified"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Interrupted · 0/112 cells · Unverified"].exists)
    }
    #endif

    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
    
}
