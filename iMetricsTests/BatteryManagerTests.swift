import XCTest
@testable import iMetrics

class BatteryManagerTests: XCTestCase {

    var batteryManager: BatteryManager!

    override func setUp() {
        super.setUp()
        batteryManager = BatteryManager()
    }

    override func tearDown() {
        batteryManager = nil
        super.tearDown()
    }

    func testInitialization() {
        XCTAssertNotNil(batteryManager, "BatteryManager should be initialized.")
        
        // Check initial state
        XCTAssert(batteryManager.level >= 0 && batteryManager.level <= 100, "Initial battery level should be between 0 and 100.")
        XCTAssertFalse(batteryManager.state.isEmpty, "Initial state should not be empty.")
        XCTAssertFalse(batteryManager.chargingType.isEmpty, "Initial charging type should not be empty.")
        XCTAssertFalse(batteryManager.thermalState.isEmpty, "Initial thermal state should not be empty.")
    }

    func testMonitoringStartsAndStops() {
        // Note: We can't easily test the notification handling in a standard unit test.
        // This test will just ensure the methods can be called without crashing.
        batteryManager.startMonitoring()
        // Perform some action or wait
        batteryManager.stopMonitoring()
    }
}
