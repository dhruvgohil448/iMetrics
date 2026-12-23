
import XCTest
import UIKit

final class iMetricsUITests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        let phone = await MainActor.run { UIDevice.current.userInterfaceIdiom == .phone }
        try XCTSkipUnless(phone, "The iPad viewer has a separate test suite.")
        continueAfterFailure = false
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
    private var duo: Bool {
        ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] == "iPhone19,4"
    }

    private func openScreenCheck(_ title: String, _ app: XCUIApplication) {
        tap(duo && title == "Start touch check" ? "Touch check" : title, app)
        if duo { tap("Outer display", app) }
    }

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

    func testPrivacyBeforeInspection() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Settings", app)
        tap("How your data is used", app)
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["I agree, authenticate"].exists)
        XCTAssertFalse(app.buttons["Start measurement"].exists)
    }

    func testCheckGridAndCamera() {
        let app = startPilot()
        tap("No danger observed", app)
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout: 6))
        for title in ["Camera", "Guided checks", "Motion sensors", "Biometric check", "Battery & device", "Display colors"] {
            XCTAssertTrue(app.buttons[title].isHittable, title)
        }
        if app.frame.height >= 844 && app.frame.width >= 390 {
            for title in [duo ? "Touch check" : "Start touch check", "Mic & speaker"] {
                XCTAssertLessThan(app.buttons[title].frame.maxY + 6, app.buttons["Inspect"].frame.minY)
            }
        }
        capture("CheckGrid", app)
        tap("Camera", app)
        XCTAssertTrue(app.staticTexts["Camera requires a physical iPhone"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Take photo"].exists)
        tap("Done", app)
        tap("Mic & speaker", app)
        XCTAssertTrue(app.staticTexts["Audio checks require a physical iPhone"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Record"].exists)
        tap("Done", app)
        tap("Battery & device", app)
        XCTAssertTrue(app.navigationBars["Battery & device"].waitForExistence(timeout: 5))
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
        tap("Motion sensors", app)
        XCTAssertTrue(app.staticTexts["Sensor unavailable on this device"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Start measurement"].exists)
        tap("Done", app)
    }

    func testBiometryPreview() {
        let app = startPilot()
        tap("No danger observed", app)
        XCTAssertTrue(app.buttons["Motion sensors"].waitForExistence(timeout: 6))
        tap("Biometric check", app)
        tap("Check availability", app)
        XCTAssertTrue(app.staticTexts["Biometric checks require a physical iPhone."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["I agree, authenticate"].exists)
        tap("biometry-safety-stop", app)
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Biometric check"].exists)
    }

    func testDuoDisplayChoice() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] == "iPhone19,4")
        let app = startPilot()
        tap("No danger observed", app)
        tap("Display colors", app)
        tap("Outer display", app)
        tap("Show gray", app)
        let pattern = app.descendants(matching: .any)["Close gray pattern"].firstMatch
        XCTAssertTrue(pattern.waitForExistence(timeout: 6))
        pattern.tap()
        tap("No issue seen", app)
        tap("Done", app)
        tap("Display colors", app)
        tap("Inner display", app)
        let gray = app.buttons["Show gray"]
        XCTAssertTrue(gray.waitForExistence(timeout: 6))
        XCTAssertEqual(gray.value as? String, "Not viewed")
        tap("Done", app)
        tap("Touch check", app)
        tap("Inner display", app)
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Inner (user selected) · Interrupted")).firstMatch.waitForExistence(timeout: 6))
    }

    func testDuoLandscapeActiveHome() throws {
        try XCTSkipUnless(duo)
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["New inspection"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoLandscapeDashboard", app)
        tap("New inspection", app)
        let permission = app.buttons["I have permission"]
        XCTAssertTrue(permission.waitForExistence(timeout: 6))
        sleep(1)
        XCTAssertLessThan(permission.frame.maxY, app.buttons["Home"].frame.minY, "Setup CTA should sit above dock")
        capture("DuoLandscapeSetup", app)
        permission.tap()
        XCTAssertTrue(app.buttons["No danger observed"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoLandscapeSafety", app)
        tap("No danger observed", app)
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoLandscapeGrid", app)
        tap("Home", app)
        XCTAssertTrue(app.buttons["Resume inspection"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Inspection coverage"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoLandscapeLeftActiveHome", app)
        let resume = app.buttons["Resume inspection"].frame
        let coverage = app.staticTexts["Inspection coverage"].frame
        let dock = app.buttons["Inspect"].frame
        XCTAssertGreaterThan(coverage.minX, resume.maxX - 4, "Expected two columns in Duo landscape")
        XCTAssertLessThan(abs(dock.midX - app.frame.midX), 12, "Dock should be centered across full Duo width")
        XCTAssertLessThan(resume.minX, 30, "Left column should utilize the full width below the camera header")
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["Resume inspection"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoPortraitActiveHome", app)
    }

    func testInterruptedColor() {
        let app = startPilot()
        tap("No danger observed", app)
        openScreenCheck("Display colors", app)
        tap("Show gray", app)
        XCTAssertTrue(app.descendants(matching: .any)["Close gray pattern"].firstMatch.waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        openScreenCheck("Display colors", app)
        let gray = app.buttons["Show gray"]
        XCTAssertTrue(gray.waitForExistence(timeout: 6))
        XCTAssertEqual(gray.value as? String, "Interrupted")
    }

    func testColorReview() {
        let app = startPilot()
        tap("No danger observed", app)
        openScreenCheck("Display colors", app)
        XCTAssertTrue(app.buttons["Show white"].waitForExistence(timeout: 6))
        capture("Display", app)
        tap("Show white", app)
        let pattern = app.descendants(matching: .any)["Close white pattern"].firstMatch
        XCTAssertTrue(pattern.waitForExistence(timeout: 6))
        pattern.tap()
        tap("Lines or flicker", app)
        tap("Done", app)
        openScreenCheck("Display colors", app)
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

    func testWalkthroughResume() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Start guided checks", app)
        XCTAssertTrue(app.staticTexts["Model / OS"].waitForExistence(timeout: 6))
        capture("Walkthrough", app)
        tap("Skip for now", app)
        XCTAssertTrue(app.staticTexts["Serial"].waitForExistence(timeout: 6))
        tap("Pause", app)
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        tap("Continue guided checks", app)
        XCTAssertTrue(app.staticTexts["Serial"].waitForExistence(timeout: 6))
        tap("All details match", app)
        XCTAssertTrue(app.staticTexts["IMEI(s)"].waitForExistence(timeout: 6))
        capture("Progress", app)
        tap("Pause", app)
        tap("Guided checks", app)
        tap("Skipped", app)
        XCTAssertTrue(app.staticTexts["Model / OS"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["Serial"].exists)
        app.staticTexts["Model / OS"].firstMatch.tap()
        tap("All details match", app)
        XCTAssertTrue(app.staticTexts["No skipped checks"].waitForExistence(timeout: 6))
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

    func testReportNavigationAndLayout() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Reports", app)
        let home = app.buttons["Go to Home"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        XCTAssertLessThan(home.frame.maxY, app.buttons["Reports"].frame.minY)
        capture("EmptyReports", app)
        home.tap()
        tap("Inspect", app)
        let permission = app.buttons["I have permission"]
        XCTAssertTrue(permission.waitForExistence(timeout: 10))
        capture("InspectionSetup", app)
        permission.tap()
        tap("No danger observed", app)
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout: 10))
        capture("InspectionGrid", app)
        tap("Home", app)
        tap("Archive inspection", app)
        tap("Archive and finish", app)
        XCTAssertTrue(app.buttons["New inspection"].waitForExistence(timeout: 10))
        tap("Reports", app)
        let report = app.staticTexts["Quick inspection"]
        XCTAssertTrue(report.waitForExistence(timeout: 10))
        capture("ReportList", app)
        report.tap()
        XCTAssertTrue(app.staticTexts["Inspection coverage"].waitForExistence(timeout: 10))
        capture("ReportDetail", app)
    }

    func testArchivePilot() {
        let app = startPilot()
        tap("No danger observed", app)
        openScreenCheck("Skip touch check", app)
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
        openScreenCheck("Start touch check", app)
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 6))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.54, dy: 0.51)).tap()
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts[(duo ? "Outer (user selected) · " : "") + "Interrupted · 1/112 cells · Unverified"].waitForExistence(timeout: 6))
        app.swipeUp()
        tap("Preview development PDF", app)
        XCTAssertTrue(app.staticTexts["Simulator · Preview only"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Save development PDF"].exists)
        tap("Done", app)
    }

    func testResumePilot() {
        let app = startPilot()
        tap("No danger observed", app)
        openScreenCheck("Start touch check", app)
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts[(duo ? "Outer (user selected) · " : "") + "Interrupted · 0/112 cells · Unverified"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        openScreenCheck("Skip touch check", app)
        XCTAssertTrue(app.staticTexts[(duo ? "Outer (user selected) · " : "") + "Skipped by user · 0/112 cells · Unverified"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts[(duo ? "Outer (user selected) · " : "") + "Interrupted · 0/112 cells · Unverified"].exists)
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
