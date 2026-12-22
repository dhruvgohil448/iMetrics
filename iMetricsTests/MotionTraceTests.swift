#if DEBUG
import XCTest
@testable import iMetrics

final class MotionTraceTests: XCTestCase {
    func testChargeBounds() {
        XCTAssertNil(PowerSnapshot.percent(-1))
        XCTAssertNil(PowerSnapshot.percent(.nan))
        XCTAssertNil(PowerSnapshot.percent(1.1))
        XCTAssertEqual(PowerSnapshot.percent(0), 0)
        XCTAssertEqual(PowerSnapshot.percent(0.831), 83)
        XCTAssertEqual(PowerSnapshot.percent(1), 100)
    }

    func testRestAndMovement() {
        for kind in MotionKind.allCases {
            var trace = MotionTrace(kind: kind)
            let initial = SIMD3<Double>(0, 0, kind == .rotation ? 0 : 1)
            for i in 0..<180 { trace.append(initial, at: Double(i)/40) }
            XCTAssertTrue(trace.feedback.contains("Little movement"))
            trace.append(.init(1, 0, 0), at: 4.5)
            XCTAssertEqual(trace.rate, 40, accuracy: 0.01)
            XCTAssertTrue(trace.feedback.contains("unverified"))
            trace.append(.init(.nan, 0, 0), at: 4.525)
            XCTAssertTrue(trace.feedback.contains("Incomplete"))
        }
    }

    func testUnstableRestAndGaps() {
        var trace = MotionTrace(kind: .rotation)
        for i in 0..<180 { trace.append(.init(1, 0, 0), at: Double(i)/40) }
        XCTAssertTrue(trace.feedback.contains("starting position"))
        trace.append(.zero, at: 5)
        XCTAssertTrue(trace.feedback.contains("Incomplete"))
    }
}
#endif
