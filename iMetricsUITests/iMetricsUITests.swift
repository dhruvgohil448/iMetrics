
import XCTest
import UIKit

final class iMetricsUITests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        let phone = await MainActor.run { UIDevice.current.userInterfaceIdiom == .phone }
        try XCTSkipUnless(phone, "The iPad viewer has a separate test suite.")
        continueAfterFailure = false
    }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func testChecklistTrailRetainsAnswers() {
        let app = XCUIApplication()
        #if DEBUG
        app.launchEnvironment["IMETRICS_REDUCE_MOTION"] = "1"
        #endif
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        func choose(_ name: String) {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout: 8), name)
            button.tap()
        }
        #if DEBUG
        choose("Settings")
        choose("Manual buyer checklist")
        #endif
        choose("Before purchase")
        choose("I have permission and see no danger")
        choose("Observed")
        choose("Not checked")
        XCTAssertTrue(app.staticTexts["Inspect the glass and frame"].waitForExistence(timeout: 6))
        capture("ChecklistTrail", app)
        let first = "Step 1, Compare the listing"
        XCTAssertEqual(app.buttons[first].value as? String, "Observed")
        choose(first)
        XCTAssertTrue(app.staticTexts["Compare the listing"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["Step 2, Check ownership evidence"].value as? String, "Not checked")
        choose("Needs review")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Resolve the listing discrepancy")).firstMatch.waitForExistence(timeout: 6))
    }

    func testReviewFiltersAndCorrection() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        #if DEBUG
        app.launchEnvironment["IMETRICS_REDUCE_MOTION"] = "1"
        #endif
        app.launch()
        func tapItem(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        #if DEBUG
        tapItem("Settings")
        tapItem("Manual buyer checklist")
        #endif
        tapItem("Before purchase")
        tapItem("I have permission and see no danger")
        tapItem("Not checked")
        tapItem("Needs review")
        tapItem("Concerns")
        XCTAssertEqual(app.buttons["Concerns"].value as? String, "1")
        XCTAssertTrue(app.buttons["Check ownership evidence"].waitForExistence(timeout: 5))
        sleep(1)
        capture("ConcernFilter", app)
        tapItem("Check ownership evidence")
        tapItem("Observed")
        XCTAssertTrue(app.staticTexts["No concerns recorded."].waitForExistence(timeout: 6))
        tapItem("Not checked")
        XCTAssertEqual(app.buttons["Compare the listing"].value as? String, "Skipped")
        XCTAssertEqual(app.buttons["Inspect the glass and frame"].value as? String, "Unanswered")
        tapItem("Continue checklist")
        XCTAssertTrue(app.staticTexts["Inspect the glass and frame"].waitForExistence(timeout: 6))
    }

    func testBeforeResetGuideKeepsOriginalNotes() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        func choose(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        #if DEBUG
        choose("Settings")
        choose("Manual buyer checklist")
        #endif
        choose("Before purchase")
        choose("I have permission and see no danger")
        for _ in 0..<7 { choose("Observed") }
        choose("Before reset")
        XCTAssertTrue(app.staticTexts["Seller release"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Backup and consent"].exists)
        XCTAssertTrue(app.buttons["Share checklist"].exists)
        capture("BeforeReset", app)
        app.navigationBars["Before reset"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Your notes"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["Compare the listing"].value as? String, "Observed")
        choose("Compare the listing")
        choose("Not checked")
        XCTAssertTrue(app.buttons["Revisit skipped check"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Before reset"].exists)
    }

    func testOptionalSkipRecovery() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        func choose(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        #if DEBUG
        choose("Settings")
        choose("Manual buyer checklist")
        #endif
        choose("After reset")
        choose("I have permission and see no danger")
        choose("Not checked")
        for title in ["Remote Management", "Buyer unlock", "Confirm the phone and retest", "Transaction record"] {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 6))
            choose("Observed")
        }
        let revisit = app.buttons["Revisit skipped check"]
        XCTAssertTrue(revisit.waitForExistence(timeout: 8))
        XCTAssertEqual(revisit.value as? String, "Online activation")
        capture("SkipReview", app)
        choose("Revisit skipped check")
        choose("Not checked")
        choose("Revisit skipped check")
        choose("Observed")
        XCTAssertTrue(app.staticTexts["Your notes"].waitForExistence(timeout: 6))
        XCTAssertFalse(revisit.exists)
        XCTAssertTrue(app.buttons["Share checklist"].exists)
    }

    #if !DEBUG
    func testLargeTextChecklistPreview() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        let preview = app.buttons["Preview purchase checks"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["checklist.phone"].exists)
        capture("LargeHome", app)
        preview.tap()
        XCTAssertTrue(app.staticTexts["7.  Review battery health"].waitForExistence(timeout: 6))
        preview.tap()
        app.buttons["Before purchase"].tap()
        XCTAssertTrue(app.buttons["Stop for safety"].waitForExistence(timeout: 6))
    }
    #endif

    func testActivationReview() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        func choose(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10), label)
            button.tap()
        }
        #if DEBUG
        choose("Settings")
        choose("Manual buyer checklist")
        #endif
        XCTAssertTrue(app.buttons["After reset"].waitForExistence(timeout: 10))
        capture("ChecklistHome", app)
        let artwork = app.buttons["checklist.phone"]
        XCTAssertEqual(artwork.value as? String, "Front")
        artwork.tap()
        XCTAssertEqual(artwork.value as? String, "Back")
        capture("ChecklistBack", app)
        artwork.swipeLeft()
        XCTAssertEqual(artwork.value as? String, "Front")
        choose("Preview purchase checks")
        XCTAssertTrue(app.staticTexts["7.  Review battery health"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["7.  Review battery health"].isHittable)
        capture("ScopePreview", app)
        choose("Preview purchase checks")
        XCTAssertFalse(app.staticTexts["7.  Review battery health"].exists)
        choose("After reset")
        choose("I have permission and see no danger")
        XCTAssertTrue(app.buttons["Needs review"].waitForExistence(timeout: 6))
        capture("Activation", app)
        choose("Needs review")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Stop the purchase")).firstMatch.waitForExistence(timeout: 8))
        capture("ActivationReview", app)
        XCTAssertFalse(app.buttons["Share PDF"].exists)
    }

    func testAccountFreeEntry() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()

        #if DEBUG
        XCTAssertTrue(app.staticTexts["Check this iPhone"].waitForExistence(timeout: 5))
        #else
        XCTAssertTrue(app.buttons["Before purchase"].waitForExistence(timeout: 5))
        #endif
        XCTAssertFalse(app.buttons["Start Test"].exists)
    }

    func testPremiumDoesNotBlockLocalUse() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        #if DEBUG
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 8))
        app.buttons["Settings"].tap()
        #endif
        XCTAssertTrue(app.buttons["Premium & account"].waitForExistence(timeout: 8))
        app.buttons["Premium & account"].tap()
        XCTAssertTrue(app.buttons["Restore purchases"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.navigationBars["Premium"].exists)
    }

    func testIndependentPurchaseAndResetDrafts() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        func tap(_ name: String) {
            let item = app.buttons[name]
            XCTAssertTrue(item.waitForExistence(timeout: 10), name)
            item.tap()
        }
        func launch() {
            app.launch()
            #if DEBUG
            tap("Settings")
            tap("Manual buyer checklist")
            #endif
        }
        func start(_ stage: String) {
            tap(stage)
            let toggle = app.switches["Save progress on this iPhone"]
            XCTAssertTrue(toggle.waitForExistence(timeout: 8))
            XCTAssertEqual(toggle.value as? String, "0")
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            tap("I have permission and see no danger")
        }
        launch()
        start("Before purchase")
        tap("Observed")
        tap("Review notes")
        tap("Save and return home")
        tap("After reset")
        tap("Back")
        start("After reset")
        tap("Stop for safety")
        tap("Save and return home")
        tap("Before purchase")
        XCTAssertTrue(app.buttons["Resume checklist"].waitForExistence(timeout: 8))
        app.terminate()
        launch()
        tap("After reset")
        XCTAssertTrue(app.buttons["View stopped checklist"].waitForExistence(timeout: 8))
        capture("StoppedDraft", app)
        tap("Delete saved notes")
        tap("Delete notes")
        tap("Resume checklist")
        tap("I have permission and see no danger")
        XCTAssertTrue(app.staticTexts["Check ownership evidence"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["Step 1, Compare the listing"].value as? String, "Observed")
    }

    func testTemporaryChecklistLeavesNoDraft() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        func tap(_ name: String) {
            let item = app.buttons[name]
            XCTAssertTrue(item.waitForExistence(timeout: 8), name)
            item.tap()
        }
        func launch() {
            app.launch()
            #if DEBUG
            tap("Settings")
            tap("Manual buyer checklist")
            #endif
        }
        launch()
        tap("After reset")
        tap("I have permission and see no danger")
        tap("Observed")
        XCTAssertTrue(app.staticTexts["Remote Management"].waitForExistence(timeout: 8))
        app.terminate()
        launch()
        XCTAssertTrue(app.buttons["After reset"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["Resume checklist"].exists)
        XCTAssertFalse(app.buttons["Share saved notes"].exists)
    }

    func testSavedChecklistSurvivesRelaunchAndLocksAfterStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        func tap(_ name: String) {
            let item = app.buttons[name]
            XCTAssertTrue(item.waitForExistence(timeout: 8), name)
            item.tap()
        }
        func launch() {
            app.launch()
            #if DEBUG
            tap("Settings")
            tap("Manual buyer checklist")
            #endif
        }
        launch()
        tap("Before purchase")
        let toggle = app.switches["Save progress on this iPhone"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        tap("I have permission and see no danger")
        tap("Observed")
        XCTAssertTrue(app.staticTexts["Check ownership evidence"].waitForExistence(timeout: 6))
        app.terminate()
        launch()
        XCTAssertTrue(app.buttons["Share saved notes"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Delete saved notes"].isHittable)
        XCTAssertTrue(app.buttons["Resume checklist"].isHittable)
        XCTAssertTrue(app.staticTexts["1 of 7 answered"].exists)
        capture("SavedDraft", app)
        tap("Resume checklist")
        tap("I have permission and see no danger")
        XCTAssertTrue(app.staticTexts["Check ownership evidence"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["Step 1, Compare the listing"].value as? String, "Observed")
        tap("Stop for safety")
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 6))
        app.terminate()
        launch()
        tap("View stopped checklist")
        XCTAssertFalse(app.buttons["Continue checklist"].exists)
        tap("Clear and finish")
        tap("Delete notes")
        app.terminate()
        launch()
        XCTAssertTrue(app.buttons["Before purchase"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["View stopped checklist"].exists)
    }

    func testManualChecklistSafetyStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        func select(_ name: String) {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout: 8), name)
            button.tap()
        }
        #if DEBUG
        select("Settings")
        select("Manual buyer checklist")
        #endif
        select("Before purchase")
        select("I have permission and see no danger")
        select("Observed")
        select("Stop for safety")
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Observed"].exists)
        XCTAssertTrue(app.buttons["Share checklist"].exists)
        select("Clear and finish")
        select("Delete notes")
        select("After reset")
        select("I have permission and see no danger")
        XCTAssertTrue(app.staticTexts["Online activation"].waitForExistence(timeout: 6))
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
        tap("Start quick inspection", app)
        tap("I have permission", app)
        return app
    }

    private func tap(_ title: String, _ app: XCUIApplication) {
        let button = app.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 6), title)
        button.tap()
    }

    func testFirstChecksResumeAndReachTouch() {
        let app = startPilot()
        tap("No danger observed", app)
        XCTAssertTrue(app.staticTexts["Is this the phone advertised?"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Camera"].exists)
        capture("FirstQuestion", app)
        tap("All details match", app)
        XCTAssertTrue(app.staticTexts["Can the seller show proof of ownership?"].waitForExistence(timeout: 6))
        tap("Pause", app)
        app.terminate()
        app.launch()
        tap("Resume inspection", app)
        XCTAssertTrue(app.staticTexts["Can the seller show proof of ownership?"].waitForExistence(timeout: 6))
        tap("Skip for now", app)
        XCTAssertTrue(app.staticTexts["How does the screen look?"].waitForExistence(timeout: 6))
        tap("No visible issue", app)
        XCTAssertTrue(app.buttons["Start touch check"].waitForExistence(timeout: 6))
        capture("TouchIntro", app)
        tap("Start touch check", app)
        if duo { tap("Outer display", app) }
        tap("Pause", app)
        XCTAssertTrue(app.staticTexts["Touch attempt saved"].waitForExistence(timeout: 6))
        capture("TouchFollowUp", app)
        tap("Pause", app)
        tap("Resume inspection", app)
        openScreenCheck("Check display colors", app)
        XCTAssertTrue(app.buttons["Show white"].waitForExistence(timeout: 6))
    }

    func testPersonalInspectionReturnsFromTools() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Start quick inspection", app)
        tap("My phone", app)
        tap("I agree to start", app)
        tap("No danger observed", app)
        tap("All checks", app)
        tap("Back to first checks", app)
        XCTAssertTrue(app.staticTexts["How does the screen look?"].waitForExistence(timeout: 6))
        tap("Skip for now", app)
        XCTAssertTrue(app.staticTexts["Is the back glass intact?"].waitForExistence(timeout: 6))
    }

    func testFirstCheckMismatchOpensReview() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("Mismatch", app)
        XCTAssertTrue(app.staticTexts["Follow-up needed"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["Can the seller show proof of ownership?"].exists)
    }

    func testSetupSurvivesTabSwitches() {
        let app = startPilot()
        tap("Reports", app)
        tap("Go to Home", app)
        tap("Continue setup", app)
        XCTAssertTrue(app.buttons["No danger observed"].waitForExistence(timeout: 6))
        tap("Home", app)
        tap("Full inspection", app)
        XCTAssertTrue(app.buttons["I have permission"].waitForExistence(timeout: 6))
        tap("I have permission", app)
        tap("Home", app)
        tap("Inspect", app)
        tap("No danger observed", app)
        tap("All checks", app)
        XCTAssertTrue(app.buttons["Guided checks"].waitForExistence(timeout: 6))
    }

    func testFullAccessoriesRequireHardware() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Full inspection", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        tap("All checks", app)
        let tile = app.buttons["Connectivity"]
        XCTAssertTrue(tile.waitForExistence(timeout: 6))
        if !tile.isHittable { app.swipeUp() }
        tap("Connectivity", app)
        tap("Accessories", app)
        XCTAssertTrue(app.staticTexts["Accessory checks require a physical iPhone."].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Read NFC test tag"].exists)
        XCTAssertFalse(app.buttons["Choose Bluetooth accessory"].exists)
        XCTAssertFalse(app.buttons["Save accessory observation"].exists)
    }

    func testConnectivityPreviewDoesNotProbeSimulator() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
        let tile = app.buttons["Connectivity"]
        XCTAssertTrue(tile.waitForExistence(timeout: 6))
        if !tile.isHittable { app.swipeUp() }
        tap("Connectivity", app)
        XCTAssertTrue(app.staticTexts["Network checks require a physical iPhone."].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Check internet access"].exists)
        XCTAssertFalse(app.buttons["Save observation"].exists)
        tap("Done", app)
        XCTAssertTrue(app.buttons["Connectivity"].waitForExistence(timeout: 6))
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
        tap("All checks", app)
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
        XCTAssertFalse(app.buttons["Play three tones"].exists)
        tap("Done", app)
        tap("Battery & device", app)
        XCTAssertTrue(app.navigationBars["Battery & device"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Haptics and charging checks require a physical iPhone."].exists)
        XCTAssertFalse(app.buttons["Play two taps"].exists)
        XCTAssertFalse(app.buttons["Watch for charging"].exists)
    }

    func testPilotHome() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 6))
        let dock = app.buttons["Home"]
        for name in ["Settings", "Start quick inspection", "Full inspection"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.isHittable, name)
            XCTAssertLessThan(button.frame.maxY, dock.frame.minY, name)
        }
        capture("PilotHome", app)
        tap("Full inspection", app)
        XCTAssertTrue(app.buttons["I have permission"].waitForExistence(timeout: 6))
    }

    func testWelcomeAndMotion() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Safety guide"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Safety guide"].isHittable)
        capture("Home", app)
        tap("Safety guide", app)
        XCTAssertTrue(app.staticTexts["Check first"].waitForExistence(timeout: 6))
        tap("Done", app)
        tap("Settings", app)
        tap("Welcome tour", app)
        XCTAssertTrue(app.staticTexts["Welcome to iMetrics"].waitForExistence(timeout: 5))
        capture("Welcome", app)
        tap("Continue", app)
        tap("Continue", app)
        tap("Get started", app)
        tap("Start quick inspection", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        tap("All checks", app)
        tap("Motion sensors", app)
        XCTAssertTrue(app.staticTexts["Sensor unavailable on this device"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Start measurement"].exists)
        tap("Done", app)
    }

    func testBiometryPreview() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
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
        tap("All checks", app)
        tap("Display colors", app)
        tap("Outer display", app)
        tap("Show gray", app)
        let pattern = app.descendants(matching: .any)["Close gray pattern"].firstMatch
        XCTAssertTrue(pattern.waitForExistence(timeout: 6))
        assertFullWindow(pattern, app)
        capture("FullGray", app)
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

    func testLandscapeAccessibilityEntry() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        let entries = app.buttons.matching(identifier: "Start quick inspection")
        XCTAssertTrue(entries.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(entries.count, 1)
        capture("AccessibleLandscapeHome", app)
        entries.firstMatch.tap()
        XCTAssertTrue(app.buttons["I have permission"].waitForExistence(timeout: 8))
    }

    func testDuoLandscapeActiveHome() throws {
        try XCTSkipUnless(duo)
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 6))
        sleep(1)
        capture("DuoLandscapeDashboard", app)
        tap("Start quick inspection", app)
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
        tap("All checks", app)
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
        tap("All checks", app)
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
        tap("All checks", app)
        openScreenCheck("Display colors", app)
        XCTAssertTrue(app.buttons["Show white"].waitForExistence(timeout: 6))
        capture("Display", app)
        tap("Show white", app)
        let pattern = app.descendants(matching: .any)["Close white pattern"].firstMatch
        XCTAssertTrue(pattern.waitForExistence(timeout: 6))
        assertFullWindow(pattern, app)
        capture("FullWhite", app)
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
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 6))
    }

    func testWirelessPadIsFullOnly() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Start quick inspection", app)
        tap("Device & purchase details", app)
        XCTAssertTrue(app.switches["Trusted Wi-Fi"].waitForExistence(timeout: 6))
        let pad = app.switches["Wireless charging pad"]
        XCTAssertFalse(pad.exists)
        tap("Done", app)
        tap("Full", app)
        tap("Device & purchase details", app)
        XCTAssertTrue(pad.waitForExistence(timeout: 6))
        XCTAssertTrue(app.switches["Connected Bluetooth LE accessory"].exists)
        #if !IMETRICS_MANAGED
        XCTAssertFalse(app.switches["NFC test tag (NDEF)"].exists)
        #endif
        XCTAssertEqual(pad.value as? String, "0")
        pad.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(pad.value as? String, "1")
        tap("Done", app)
        tap("Device & purchase details", app)
        XCTAssertTrue(pad.waitForExistence(timeout: 6))
        XCTAssertEqual(pad.value as? String, "1")
    }

    func testPlanAndDeviceDetails() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Start quick inspection", app)
        tap("Device & purchase details", app)
        XCTAssertTrue(app.navigationBars["Device details"].waitForExistence(timeout: 6))
        capture("Device", app)
        tap("Done", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        tap("All checks", app)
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
        tap("All checks", app)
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
        tap("All checks", app)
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
        tap("All checks", app)
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout: 10))
        capture("InspectionGrid", app)
        tap("Home", app)
        tap("Archive inspection", app)
        tap("Archive and finish", app)
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 10))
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
        tap("All checks", app)
        openScreenCheck("Skip touch check", app)
        XCTAssertTrue(app.staticTexts["Pause before payment"].waitForExistence(timeout: 6))
        app.buttons["Home"].tap()
        tap("Archive inspection", app)
        tap("Archive and finish", app)
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 6))
        app.buttons["Reports"].tap()
        XCTAssertTrue(app.staticTexts["Quick inspection"].waitForExistence(timeout: 6))
    }



    func testDarkSafetyStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launchEnvironment["IMETRICS_DARK_TEST"] = "1"
        app.launch()
        tap("Start quick inspection", app)
        tap("I have permission", app)
        tap("Stop for safety", app)
        XCTAssertTrue(app.staticTexts["Stop testing"].waitForExistence(timeout: 6))
        capture("DarkStop", app)
    }

    func testSafetyStop() {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["Start quick inspection"].waitForExistence(timeout: 6))
        capture("Home", app)
        tap("Start quick inspection", app)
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

    func testHandoverPreviewReturnsToInspection() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
        XCTAssertTrue(app.buttons["Guided checks"].waitForExistence(timeout: 6))
        app.swipeUp()
        tap("Handover guide", app)
        XCTAssertTrue(app.staticTexts["Before reset"].waitForExistence(timeout: 6))
        tap("Preview report and worksheet", app)
        XCTAssertTrue(app.staticTexts["Simulator · Preview only"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["Save development PDF"].exists)
        tap("Done", app)
        XCTAssertTrue(app.navigationBars["Handover guide"].waitForExistence(timeout: 6))
        tap("Close guide", app)
        XCTAssertTrue(app.buttons["Handover guide"].waitForExistence(timeout: 6))
    }

    func testSampleAndPreview() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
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

    private func startFullTouch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["IMETRICS_UI_TEST"] = UUID().uuidString
        app.launch()
        tap("Full inspection", app)
        tap("I have permission", app)
        tap("No danger observed", app)
        tap("All checks", app)
        openScreenCheck("Start touch check", app)
        return app
    }

    private func assertFullWindow(_ element: XCUIElement, _ app: XCUIApplication) {
        let frame = element.frame
        XCTAssertEqual(frame.minX, app.frame.minX, accuracy: 1)
        XCTAssertEqual(frame.minY, app.frame.minY, accuracy: 1)
        XCTAssertEqual(frame.maxX, app.frame.maxX, accuracy: 1)
        XCTAssertEqual(frame.maxY, app.frame.maxY, accuracy: 1)
    }

    func testEdgeToEdgeTouch() {
        let app = startFullTouch()
        let grid = app.descendants(matching: .any)["touch-grid"].firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 6))
        assertFullWindow(grid, app)
        let move = app.buttons["Move controls"]
        XCTAssertTrue(move.waitForExistence(timeout: 6))
        for x in [0.025, 0.975] {
            app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.96)).tap()
        move.tap()
        XCTAssertGreaterThan(move.frame.midY, app.frame.midY)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.05)).tap()
        XCTAssertEqual(grid.value as? String, "108 squares remaining")
        capture("FullGrid", app)
        tap("Pause", app)
    }

    func testFullTouchPinch() {
        let app = startFullTouch()
        let grid = app.descendants(matching: .any)["touch-grid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 6))
        grid.pinch(withScale: 0.4, velocity: -1)
        XCTAssertTrue(app.staticTexts["Pinch recorded · Peak contacts: 2"].waitForExistence(timeout: 6))
        tap("Pause", app)
        let summary = NSPredicate(format: "label CONTAINS %@", "Unverified · Peak contacts: 2 · Pinch and release observed")
        XCTAssertTrue(app.staticTexts.matching(summary).firstMatch.waitForExistence(timeout: 6))
    }

    func testFullTouchSingleContact() {
        let app = startFullTouch()
        let prompt = "Pinch with two fingers and lift both · Peak contacts: "
        XCTAssertTrue(app.staticTexts[prompt + "0"].waitForExistence(timeout: 6))
        let point = app.coordinate(withNormalizedOffset: CGVector(dx: 0.54, dy: 0.51))
        point.tap()
        point.tap()
        XCTAssertTrue(app.staticTexts[prompt + "1"].waitForExistence(timeout: 6))
        tap("Pause", app)
        let summary = NSPredicate(format: "label CONTAINS %@", "Unverified · Peak contacts: 1 · Pinch and release unconfirmed")
        XCTAssertTrue(app.staticTexts.matching(summary).firstMatch.waitForExistence(timeout: 6))
    }

    func testTouchRetryStartsEmpty() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
        openScreenCheck("Start touch check", app)
        XCTAssertTrue(app.staticTexts["Slide your finger over every square."].waitForExistence(timeout: 6))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.54, dy: 0.51)).tap()
        tap("Pause", app)
        openScreenCheck(duo ? "Touch check" : "Retry touch check", app)
        XCTAssertTrue(app.staticTexts["Dots mark previous gaps. Trace every square again."].waitForExistence(timeout: 6))
        tap("Pause", app)
        let prefix = duo ? "Outer (user selected) · " : ""
        for count in [0, 1] {
            XCTAssertTrue(app.staticTexts[prefix + "Interrupted · \(count)/112 cells · Unverified"].waitForExistence(timeout: 6))
        }
    }

    func testResumePilot() {
        let app = startPilot()
        tap("No danger observed", app)
        tap("All checks", app)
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
