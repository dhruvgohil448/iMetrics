import XCTest
import SwiftUI
@testable import iMetrics

class BatteryHealthViewTests: XCTestCase {

    func testBatteryHealthViewInitialization() {
        let feature = TestFeature(
            name: "Battery Health",
            iconName: "battery.100",
            description: "Test description"
        )
        
        let view = BatteryHealthView(
            feature: .constant(feature),
            isPresented: .constant(true)
        )

        XCTAssertNotNil(view, "BatteryHealthView should initialize successfully.")
        XCTAssertNotNil(view.body, "The view body should not be nil.")
    }
}
