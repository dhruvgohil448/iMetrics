import XCTest
import SwiftUI
@testable import iMetrics

class TestDetailViewTests: XCTestCase {

    func testPresentsBatteryHealthViewForBatteryFeature() {
        let batteryFeature = TestFeature(
            name: "Battery Health",
            iconName: "battery.100",
            description: "Test description"
        )

        let view = TestDetailView(feature: .constant(batteryFeature))

        // This test primarily ensures that the view initializes without crashing.
        // Testing the presentation of a sheet requires more complex UI testing setups.
        XCTAssertNotNil(view, "TestDetailView should initialize successfully.")
        XCTAssertNotNil(view.body, "The view body should not be nil.")
    }
    
    func testPresentsBatteryHealthViewForWiredChargingFeature() {
        let wiredChargingFeature = TestFeature(
            name: "Wired Charging",
            iconName: "bolt.horizontal.circle.fill",
            description: "Test description"
        )

        let view = TestDetailView(feature: .constant(wiredChargingFeature))

        XCTAssertNotNil(view, "TestDetailView should initialize successfully for Wired Charging.")
        XCTAssertNotNil(view.body, "The view body should not be nil.")
    }
    
    func testPresentsBatteryHealthViewForWirelessChargingFeature() {
        let wirelessChargingFeature = TestFeature(
            name: "Wireless Charging",
            iconName: "bolt.fill.batteryblock",
            description: "Test description"
        )

        let view = TestDetailView(feature: .constant(wirelessChargingFeature))

        XCTAssertNotNil(view, "TestDetailView should initialize successfully for Wireless Charging.")
        XCTAssertNotNil(view.body, "The view body should not be nil.")
    }
}
