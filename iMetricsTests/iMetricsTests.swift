import XCTest
@testable import iMetrics

private final class FakeTouchAdapter: DiagnosticAdapter {
    enum Failure: Error { case denied }
    var denied = false
    var cleaned = false
    func prepare() async throws {
        if denied { throw Failure.denied }
    }
    func execute() async throws -> TouchCoverage {
        TouchCoverage(reachable: [0, 1, 2], sampled: [0, 2])
    }
    func cleanup() async { cleaned = true }
}

final class TouchRuleTests: XCTestCase {
    func testNoInterpolationOrEmptyPass() async throws {
        let adapter = FakeTouchAdapter()
        let sample = try await adapter.collect()
        XCTAssertTrue(adapter.cleaned)
        XCTAssertEqual(sample.gaps, [1])
        XCTAssertEqual(sample.evaluate(), .unverified(.missingInput))
        XCTAssertEqual(TouchCoverage(reachable: [], sampled: []).evaluate(), .unverified(.missingInput))
        let complete = TouchCoverage(reachable: [0, 2], sampled: [0, 2])
        XCTAssertEqual(complete.evaluate(), .pass)
        for reason in [BlockReason.denied, .timedOut, .interrupted, .offline, .skipped] {
            XCTAssertEqual(complete.evaluate(interruption: reason), .unverified(reason))
        }
    }

    func testCleanupOnDenial() async throws {
        let adapter = FakeTouchAdapter()
        adapter.denied = true
        do {
            _ = try await adapter.collect()
            XCTFail("Denied preparation must stop execution")
        } catch FakeTouchAdapter.Failure.denied {
            XCTAssertTrue(adapter.cleaned)
        }
    }
}
