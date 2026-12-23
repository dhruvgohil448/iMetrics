#if DEBUG
import XCTest
@testable import iMetrics

final class DuoTests: XCTestCase {
    func testDuoCapabilities() throws {
        let duo = try XCTUnwrap(Registry.profile(for: "iPhone19,4"))
        XCTAssertTrue(duo.dualDisplay)
        XCTAssertEqual(duo.biometry, "Touch ID")
        XCTAssertFalse(duo.controls.contains(.home))
        XCTAssertEqual(duo.port, .usbC)
        XCTAssertFalse(duo.telephoto)
        XCTAssertFalse(duo.controlSummary.contains("Ring/Silent"))
    }

    func testScreenHistoryAndRetriesStaySeparate() throws {
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                 model: "iPhone19,4", os: "27.3", build: "1", simulator: false,
                                 consent: Consent(version: 1, granted: Date()))
        for screen in [InspectionScreen.outer, .inner, .outer] {
            session.pendingScreen = screen
            session.pendingPattern = .white
            XCTAssertTrue(session.recordPattern(.white, response: screen == .inner ? .skipped : .clear, at: Date()))
            XCTAssertNil(session.pendingScreen)
            session.pendingScreen = screen
            session.pending = Date()
            session.finish(cells: [0], reason: .interrupted, durationMS: 100, at: Date())
            XCTAssertNil(session.pendingScreen)
        }
        let library = InspectionLibrary(active: session)
        let copy = try JSONDecoder().decode(InspectionLibrary.self, from: JSONEncoder().encode(library))
        try copy.validate()
        let restored = try XCTUnwrap(copy.active)
        XCTAssertEqual(restored.viewedPatterns(on: .outer), 1)
        XCTAssertEqual(restored.viewedPatterns(on: .inner), 0)
        XCTAssertNil(restored.displayHistory[1].retryOf)
        XCTAssertNil(restored.records[1].retryOf)
        XCTAssertEqual(restored.displayHistory[2].retryOf, restored.displayHistory[0].id)
        XCTAssertEqual(restored.records[2].retryOf, restored.records[0].id)
        XCTAssertTrue(restored.records[1].summary.contains("Inner"))
        session.records[2].retryOf = restored.records[1].id
        XCTAssertThrowsError(try InspectionLibrary(active: session).validate())
    }
}
#endif
