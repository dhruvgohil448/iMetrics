#if DEBUG
import XCTest
@testable import iMetrics

final class ConnectivityTests: XCTestCase {
    private func inspection(simulator: Bool = false, scope: Scope = .quick) -> Inspection {
        Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: false,
                   model: "iPhone17,1", os: "18", build: "1", simulator: simulator,
                   consent: Consent(version: 1, granted: Date()), deviceDetails: DeviceDetails())
    }

    @MainActor
    func testSwitchingTabsPreservesSetupAndDiscardClearsIt() {
        let model = PilotModel()
        model.busy = false
        model.switchTab(.inspect)
        model.details.wifi = true
        model.secondPhone = true
        model.grantConsent()
        model.switchTab(.reports)
        model.switchTab(.home)
        model.switchTab(.inspect)
        XCTAssertEqual(model.page, .safety)
        XCTAssertTrue(model.details.wifi)
        XCTAssertTrue(model.secondPhone)
        model.selectPlan(.full)
        XCTAssertEqual(model.page, .consent)
        XCTAssertTrue(model.details.wifi)
        model.discardSetup()
        XCTAssertFalse(model.hasSetupDraft)
        XCTAssertFalse(model.details.wifi)
        XCTAssertFalse(model.secondPhone)
        XCTAssertEqual(model.scope, .quick)
        XCTAssertEqual(model.tab, .home)
    }

    func testBatteryReadRequiresOneValidByte() {
        for invalid in [nil, Data(), Data([101]), Data([255]), Data([12, 0])] {
            XCTAssertFalse(AccessoryRead.validBattery(invalid))
        }
        for percent in [0, 50, 100] {
            XCTAssertTrue(AccessoryRead.validBattery(Data([UInt8(percent)])))
        }
    }

    @MainActor
    func testAccessorySigningConfiguration() {
        let purpose = Bundle.main.object(forInfoDictionaryKey: "NFCReaderUsageDescription") as? String
        XCTAssertTrue(AccessoryRead.supported.contains(.bluetooth))
        #if IMETRICS_MANAGED
        XCTAssertTrue(AccessoryRead.supported.contains(.nfc))
        XCTAssertFalse(purpose?.isEmpty ?? true)
        #else
        XCTAssertFalse(AccessoryRead.supported.contains(.nfc))
        XCTAssertNil(purpose)
        XCTAssertEqual(inspection(scope: .full).plan.reason(for: "NW-10"), "NFC unavailable in this build")
        XCTAssertNil(PremiumAccess.endpoint)
        let reader = AccessoryReader()
        reader.start(.nfc)
        XCTAssertFalse(reader.running)
        XCTAssertNil(reader.result)
        #endif
    }

    func testAccessoryGatesAndPersistence() throws {
        for check in AccessoryRead.allCases {
            var session = inspection(scope: .full)
            XCTAssertNotNil(session.plan.missing[check.rawValue])
            XCTAssertFalse(session.record(check.rawValue, answer: check.label, at: Date()))
            session.deviceDetails?.bluetooth = true
            session.deviceDetails?.nfcTag = true
            var simulator = inspection(simulator: true, scope: .full)
            simulator.deviceDetails = session.deviceDetails
            var quick = inspection()
            quick.deviceDetails = session.deviceDetails
            var stopped = session
            stopped.safetyStop = true
            var unsigned = session
            unsigned.consent = nil
            for var blocked in [simulator, quick, stopped, unsigned] {
                XCTAssertFalse(blocked.record(check.rawValue, answer: check.label, at: Date()))
            }
            XCTAssertFalse(session.record(check.rawValue, answer: "Passed", at: Date()))
            XCTAssertTrue(session.record(check.rawValue, answer: check.label, at: Date()))
            XCTAssertEqual(session.observations.last?.attempt.outcome, .unverified(.missingInput))
            session.safetyStop = true
            session.safetyDate = Date()
            let data = try JSONEncoder().encode(InspectionLibrary(active: session))
            try JSONDecoder().decode(InspectionLibrary.self, from: data).validate()
        }
    }

    func testRouteMustBeUnambiguous() {
        XCTAssertEqual(RouteObservation(satisfied: false, wifi: true, cellular: false), .unavailable)
        XCTAssertEqual(RouteObservation(satisfied: true, wifi: true, cellular: true), .ambiguous)
        XCTAssertEqual(RouteObservation(satisfied: true, wifi: false, cellular: false), .ambiguous)
        XCTAssertEqual(RouteObservation(satisfied: true, wifi: true, cellular: false), .active(.wifi))
        XCTAssertEqual(RouteObservation(satisfied: true, wifi: false, cellular: true), .active(.cellular))
        let changed = ConnectionEvidence.response.answer(for: .wifi, route: .active(.cellular))
        XCTAssertEqual(changed.label, "Wi-Fi route unconfirmed")
        XCTAssertEqual(changed.outcome, .unverified(.unavailable))
    }

    func testEndpointsExcludeSecretsAndInsecureSchemes() {
        for text in [nil, "http://example.com", "https://user@example.com", "https://example.com/?token=1", "https://example.com/#private"] {
            XCTAssertNil(ConnectionReader.endpoint(text))
        }
        XCTAssertNotNil(ConnectionReader.endpoint("https://example.com/check"))
    }

    func testRouteEvidenceResumesAndCannotGrantPass() throws {
        var session = inspection()
        var simulator = inspection(simulator: true)
        let wifi = ConnectionKind.wifi
        XCTAssertEqual(ConnectionKind.next(in: session), .cellular)
        XCTAssertFalse(session.record(wifi.id, answer: wifi.guide.answers[0].label, at: Date()))
        session.deviceDetails?.wifi = true
        simulator.deviceDetails?.wifi = true
        for kind in ConnectionKind.allCases {
            XCTAssertEqual(ConnectionKind.next(in: session), kind)
            for evidence in ConnectionEvidence.allCases {
                let answer = evidence.answer(for: kind, route: .active(kind))
                XCTAssertFalse(simulator.record(kind.id, answer: answer.label, at: Date()))
                XCTAssertTrue(session.record(kind.id, answer: answer.label, at: Date()))
                let attempt = try XCTUnwrap(session.observations.last?.attempt)
                XCTAssertEqual(attempt.source, .app)
                XCTAssertNotEqual(attempt.outcome, .pass)
                XCTAssertNotEqual(attempt.outcome, .fail)
            }
        }
        let data = try JSONEncoder().encode(InspectionLibrary(active: session))
        try JSONDecoder().decode(InspectionLibrary.self, from: data).validate()
    }
}
#endif
