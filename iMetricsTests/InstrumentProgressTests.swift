#if DEBUG
import XCTest
@testable import iMetrics

final class InstrumentProgressTests: XCTestCase {
    private func inspection() -> Inspection {
        var details = DeviceDetails()
        details.charger = true
        details.wifi = true
        return Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                          model: "iPhone17,1", os: "18", build: "1", simulator: false,
                          consent: Consent(version: 1, granted: Date()), deviceDetails: details)
    }

    func testNextToolRespectsLensAvailabilityAndRetries() {
        var session = inspection()
        XCTAssertTrue(session.record("CA-01", answer: "Skip for now", at: Date()))
        let progress = InstrumentProgress(session)
        XCTAssertEqual(progress.cameraDetail, "1 skipped")
        XCTAssertEqual(progress.nextLens(in: [.near, .far, .front]), .front)
        XCTAssertEqual(progress.nextLens(in: [.near, .ultraWide]), .ultraWide)
        XCTAssertTrue(session.record("CA-01", answer: CameraStep.far.guide.answers[0].label, at: Date()))
        XCTAssertEqual(InstrumentProgress(session).cameraDetail, "1 recorded")
        XCTAssertEqual(session.observations.count, 2)
    }

    @MainActor
    func testSaveKeepsPlaceUnlessReviewIsNeeded() {
        let model = PilotModel()
        var session = inspection()
        model.page = .overview
        for guide in [Guide.voice, Guide.haptics, ConnectionKind.wifi.guide] {
            XCTAssertTrue(session.record(guide.id, answer: guide.answers[0].label, at: Date()))
            XCTAssertEqual(model.destination(after: session, guided: false), .overview)
        }
        XCTAssertTrue(InstrumentProgress(session).suggestSpeaker)
        XCTAssertTrue(InstrumentProgress(session).suggestCharging)
        XCTAssertEqual(InstrumentProgress(session).connectionDetail, "Next · Cellular")
        model.page = .results
        XCTAssertEqual(model.destination(after: session, guided: false), .results)
        model.page = .overview
        XCTAssertTrue(session.record("AU-01", answer: Guide.speaker.answers[1].label, at: Date()))
        XCTAssertEqual(model.destination(after: session, guided: false), .results)
        XCTAssertFalse(InstrumentProgress(session).suggestSpeaker)
    }
}
#endif
