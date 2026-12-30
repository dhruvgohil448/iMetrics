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

    func testOneSpikeDoesNotEstablishMotion() {
        for kind in MotionKind.allCases {
            var trace = MotionTrace(kind: kind)
            for i in 0..<200 {
                trace.append(.init(i == 130 ? 1 : 0, 0, kind == .rotation ? 0 : 1), at: Double(i)/40)
            }
            XCTAssertFalse(trace.feedback.contains("Movement recorded"), trace.feedback)
        }
    }

    func testRestAndMovement() {
        for kind in MotionKind.allCases {
            var trace = MotionTrace(kind: kind)
            let initial = SIMD3<Double>(0, 0, kind == .rotation ? 0 : 1)
            for i in 0..<180 { trace.append(initial, at: Double(i)/40) }
            XCTAssertTrue(trace.feedback.contains("Little movement"))
            for i in 180..<200 { trace.append(.init(1, 0, 0), at: Double(i)/40) }
            XCTAssertEqual(trace.axisChange.x, 1)
            XCTAssertEqual(trace.longestMovement, 0.475, accuracy: 0.001)
            XCTAssertEqual(trace.rate, 40, accuracy: 0.01)
            XCTAssertTrue(trace.feedback.contains("unverified"))
            trace.append(.init(.nan, 0, 0), at: 5.0)
            XCTAssertTrue(trace.feedback.contains("Incomplete"))
        }
    }

    func testForceWithoutTiltAndSeparatedSpikesRequireRetry() {
        var force = MotionTrace(kind: .acceleration)
        var spikes = MotionTrace(kind: .rotation)
        for i in 0..<200 {
            let time = Double(i)/40
            force.append(.init(0, 0, i < 80 ? 1 : 1.5), at: time)
            spikes.append(.init(0, i >= 80 && i % 4 == 0 ? 1 : 0, 0), at: time)
        }
        for trace in [force, spikes] {
            XCTAssertEqual(trace.longestMovement, 0)
            XCTAssertTrue(trace.feedback.contains("Retry"))
        }
    }

    func testExcessiveRateAndDuplicateTimestampAreIncomplete() {
        var fast = MotionTrace(kind: .rotation)
        for i in 0..<250 { fast.append(.zero, at: Double(i)/55) }
        XCTAssertTrue(fast.feedback.contains("Incomplete"))
        var duplicate = MotionTrace(kind: .acceleration)
        for i in 0..<200 { duplicate.append(.init(0, 0, 1), at: Double(i)/40) }
        duplicate.append(.zero, at: 199.0/40)
        XCTAssertTrue(duplicate.feedback.contains("Incomplete"))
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
