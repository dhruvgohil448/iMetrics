import UIKit
import XCTest
@testable import iMetrics

class BatteryManagerTests: XCTestCase {

    @MainActor
    func testInitialization() {
        let previous = UIDevice.current.isBatteryMonitoringEnabled
        defer { UIDevice.current.isBatteryMonitoringEnabled = previous }
        let batteryManager = BatteryManager()
        XCTAssertNotNil(batteryManager, "BatteryManager should be initialized.")
        
        // Check initial state
        if let level = batteryManager.level {
            XCTAssertTrue((0...100).contains(level))
        } else {
            XCTAssertEqual(UIDevice.current.batteryLevel, -1)
        }
        XCTAssertFalse(batteryManager.state.isEmpty, "Initial state should not be empty.")
        XCTAssertFalse(batteryManager.chargingType.isEmpty, "Initial charging type should not be empty.")
        XCTAssertFalse(batteryManager.thermalState.isEmpty, "Initial thermal state should not be empty.")
    }

    @MainActor
    func testMonitoringStartsAndStops() {
        let previous = UIDevice.current.isBatteryMonitoringEnabled
        defer { UIDevice.current.isBatteryMonitoringEnabled = previous }
        let batteryManager = BatteryManager()
        // Note: We can't easily test the notification handling in a standard unit test.
        // This test will just ensure the methods can be called without crashing.
        batteryManager.startMonitoring()
        // Perform some action or wait
        batteryManager.stopMonitoring()
    }
}

#if DEBUG
final class ChargingObservationTests: XCTestCase {
    func testOnlyUnpluggedToExternalPowerOpensReview() {
        for powered in [UIDevice.BatteryState.charging, .full] {
            XCTAssertEqual(PowerSnapshot.chargingResult(initial: .unplugged, current: powered), .connected)
            XCTAssertEqual(PowerSnapshot.chargingResult(initial: powered, current: powered), .needsUnplugging)
            XCTAssertEqual(PowerSnapshot.chargingResult(initial: .unknown, current: powered), .unknown)
        }
        XCTAssertEqual(PowerSnapshot.chargingResult(initial: .unplugged, current: .unknown), .unknown)
        XCTAssertEqual(PowerSnapshot.chargingResult(initial: .unplugged, current: .unplugged), .inconclusive)
    }

    private func session(_ scope: Scope = .full, simulator: Bool = false) -> Inspection {
        var details = DeviceDetails()
        details.wirelessPad = true
        return Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: false,
                          model: "iPhone17,1", os: "18", build: "1", simulator: simulator,
                          consent: Consent(version: 1, granted: Date()), deviceDetails: details)
    }

    func testPadRequiresFullPhysicalSessionAndAccessory() {
        var missing = session()
        missing.deviceDetails?.wirelessPad = false
        var legacy = session()
        legacy.deviceDetails = nil
        var stopped = session()
        stopped.safetyStop = true
        for var inspection in [session(.quick), session(simulator: true), missing, legacy, stopped] {
            XCTAssertFalse(inspection.record("BT-10", answer: Guide.wireless.answers[0].label, at: Date()))
        }
    }

    func testPadObservationStaysUnverifiedAfterSaving() throws {
        var inspection = session()
        XCTAssertTrue(inspection.record("CT-04", answer: Guide.haptics.answers[0].label, at: Date()))
        XCTAssertTrue(InstrumentProgress(inspection).suggestWireless)
        XCTAssertFalse(inspection.record("BT-10", answer: Guide.wired.answers[0].label, at: Date()))
        XCTAssertTrue(inspection.record("BT-10", answer: Guide.wireless.answers[0].label, at: Date()))
        XCTAssertFalse(InstrumentProgress(inspection).suggestWireless)
        let data = try JSONEncoder().encode(InspectionLibrary(active: inspection))
        let library = try JSONDecoder().decode(InspectionLibrary.self, from: data)
        try library.validate()
        let attempt = try XCTUnwrap(library.active?.observations.last?.attempt)
        XCTAssertEqual(attempt.source, .buyer)
        XCTAssertEqual(attempt.outcome, .unverified(.missingInput))
    }

    #if targetEnvironment(simulator)
    @MainActor
    func testSimulatorCannotReportPower() async throws {
        XCTAssertNil(PowerSnapshot.read())
        let result = try await PowerSnapshot.watchCharging(continueWatching: { true },
                                                           countdown: { _ in XCTFail("Unexpected monitoring") })
        XCTAssertEqual(result, .inconclusive)
    }
    #else
    @MainActor
    func testPhysicalSnapshotRestoresMonitoring() throws {
        let device = UIDevice.current
        try XCTSkipUnless(device.userInterfaceIdiom == .phone)
        let original = device.isBatteryMonitoringEnabled
        defer { device.isBatteryMonitoringEnabled = original }
        for enabled in [false, true] {
            device.isBatteryMonitoringEnabled = enabled
            let sample = try XCTUnwrap(PowerSnapshot.read())
            XCTAssertEqual(device.isBatteryMonitoringEnabled, enabled)
            if let charge = sample.charge { XCTAssertTrue((0...100).contains(charge)) }
        }
    }

    @MainActor
    func testPhysicalChargingCancellationRestoresMonitoring() async throws {
        let device = UIDevice.current
        try XCTSkipUnless(device.userInterfaceIdiom == .phone)
        let original = device.isBatteryMonitoringEnabled
        defer { device.isBatteryMonitoringEnabled = original }
        device.isBatteryMonitoringEnabled = false
        var countdownStarted = false
        do {
            _ = try await PowerSnapshot.watchCharging(continueWatching: { false }) { seconds in
                countdownStarted = true
                XCTAssertEqual(seconds, 30)
                XCTAssertTrue(device.isBatteryMonitoringEnabled)
            }
            XCTAssertFalse(device.isBatteryMonitoringEnabled)
            try XCTSkipUnless(countdownStarted, "Run unplugged over Wi-Fi to exercise cancellation.")
            XCTFail("The interrupted watch returned a reading")
        } catch is CancellationError {
            XCTAssertTrue(countdownStarted)
            XCTAssertFalse(device.isBatteryMonitoringEnabled)
        }
    }
    #endif
}
#endif
