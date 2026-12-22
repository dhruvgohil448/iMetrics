import UIKit
import XCTest
@testable import iMetrics

class BatteryManagerTests: XCTestCase {

    @MainActor
    func testInitialization() {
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
        let batteryManager = BatteryManager()
        // Note: We can't easily test the notification handling in a standard unit test.
        // This test will just ensure the methods can be called without crashing.
        batteryManager.startMonitoring()
        // Perform some action or wait
        batteryManager.stopMonitoring()
    }
}
