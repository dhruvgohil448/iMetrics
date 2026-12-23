import XCTest
import UIKit

final class TabletViewerTests: XCTestCase {
    @MainActor func testReadOnlyEntry() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Open PDF"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["New inspection"].exists)
        XCTAssertFalse(app.buttons["Start touch check"].exists)
        app.buttons["Privacy"].tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Open PDF"].waitForExistence(timeout: 5))
    }
}
