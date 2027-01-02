#if DEBUG
import XCTest
import PDFKit
@testable import iMetrics

final class PilotTests: XCTestCase {
    private func pilot(scope: Scope = .quick) -> Inspection {
        Inspection(id: UUID(), created: Date(), scope: scope, secondPhone: false,
                   model: "Simulator", os: "17", build: "1", simulator: true)
    }

    func testMigrationArchiveAndPrivacy() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = InspectionStore(url: url)
        var old = pilot()
        old.pending = Date()
        try JSONEncoder().encode(old).write(to: url)
        var library = try await store.load()
        XCTAssertEqual(library.active?.id, old.id)
        XCTAssertNil(library.active?.consent)
        XCTAssertEqual(library.active?.records.first?.reason, .interrupted)
        library.active?.name = "Private label"
        library.active?.pending = Date()
        library.active?.finish(cells: [1], reason: .timedOut, durationMS: 90000, at: Date())
        XCTAssertEqual(library.active?.records.last?.retryOf, library.active?.records.first?.id)
        library.archive(at: Date())
        let archived = try XCTUnwrap(library.history.first)
        XCTAssertNil(library.active)
        library.active = pilot()
        try await store.save(library)
        let restored = try await store.load()
        XCTAssertEqual(restored.history.first?.report.id, archived.report.id)
        XCTAssertNotEqual(restored.active?.id, archived.id)
        let pdf = PilotPDF(session: archived.session, at: archived.report.generatedAt, snapshot: archived.report)
        XCTAssertFalse(try XCTUnwrap(PDFDocument(data: pdf.data)?.string).contains("Private label"))
        try await store.save(InspectionLibrary())
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testRejectFutureStoreAndWrongSession() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let future = Data(#"{"version":999}"#.utf8)
        try future.write(to: url)
        let store = InspectionStore(url: url)
        do {
            _ = try await store.load()
            XCTFail("Unexpected schema must not load")
        } catch CocoaError.fileReadUnsupportedScheme {}
        XCTAssertEqual(try Data(contentsOf: url), future)
        var first = pilot()
        first.pending = Date()
        first.finish(cells: [], reason: .skipped, durationMS: 0, at: Date())
        var second = pilot()
        second.records = first.records
        XCTAssertThrowsError(try InspectionLibrary(active: second).validate())
    }

    func testPreflightCannotResolveOwnership() {
        var session = pilot()
        var checks = Preflight()
        checks.identity = .consistent
        checks.ownership = .presented
        session.preflight = checks
        XCTAssertEqual(session.snapshot(at: Date()).tested, 0)
        checks.identity = .mismatch
        checks.ownership = .refused
        session.preflight = checks
        let report = session.snapshot(at: Date())
        XCTAssertEqual(report.verdict, .pause)
        XCTAssertEqual(report.outcomes["ID-01"], .warning)
        XCTAssertEqual(report.outcomes["ID-04"], .unverified(.denied))
        session.pending = Date()
        session.finish(cells: [], reason: .unavailable, durationMS: 1, at: Date(), source: .buyer)
        XCTAssertEqual(session.snapshot(at: Date()).verdict, .stop)
    }

    func testGridMapsEveryPixelCenterIncludingEdges() {
        // Geometry only. This never generates input or a diagnostic result.
        for (width, height, scale) in [(1206, 2622, 3), (1334, 750, 2)] {
            let bounds = CGRect(x: 0, y: 0, width: width / scale, height: height / scale)
            for y in 0..<height {
                for x in 0..<width {
                    let center = CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(scale),
                                         y: (CGFloat(y) + 0.5) / CGFloat(scale))
                    let expected = ((2 * y + 1) * 7 / height) * 8 + (2 * x + 1) * 4 / width
                    guard TouchGrid.index(center, in: bounds) == expected else {
                        return XCTFail("Unmapped or misplaced pixel at \(x), \(y)")
                    }
                }
            }
        }
    }

    func testCellBounds() {
        let bounds = CGRect(x: 0, y: 0, width: 320, height: 560)
        XCTAssertNil(TouchGrid.index(CGPoint(x: 320, y: 0), in: bounds))
        XCTAssertNil(TouchGrid.index(CGPoint(x: 0, y: -1), in: bounds))
        XCTAssertNil(TouchGrid.index(.zero, in: .zero))
        for i in 0..<112 {
            let point = CGPoint(x: (i % 8) * 40 + 20, y: (i / 8) * 40 + 20)
            XCTAssertEqual(TouchGrid.index(point, in: bounds), i)
        }
    }

    func testBuyerWorksheetStaysSeparateAndFitsLastPage() throws {
        var session = pilot()
        session.preflight = Preflight()
        session.consent = Consent(version: 1, granted: Date())
        let report = session.snapshot(at: Date())
        let preview = PilotPDF(session: session, at: Date(), snapshot: report)
        let pdf = try XCTUnwrap(PDFDocument(data: preview.data))
        let last = try XCTUnwrap(pdf.page(at: pdf.pageCount - 1)?.string)
        XCTAssertTrue(last.contains("Handover worksheet"))
        XCTAssertTrue(last.contains("All items unverified"))
        for step in Handover.before + Handover.after { XCTAssertTrue(last.contains(step.id), step.id) }
        XCTAssertTrue(last.contains("Observation date"))
        XCTAssertFalse(report.handoverConfirmed)
        XCTAssertEqual(report.tested, 0)
        XCTAssertNil(DevelopmentFile(preview))
    }

    func testHandoverExcludesBlockedStoppedAndPersonalInspections() throws {
        var session = pilot()
        session.preflight = Preflight()
        session.consent = Consent(version: 1, granted: Date())
        func hasGuide() -> Bool {
            Handover.available(for: session, report: session.snapshot(at: Date()))
        }
        XCTAssertTrue(hasGuide())
        session.preflight?.buying = false
        XCTAssertFalse(hasGuide())
        session.preflight?.buying = true
        session.preflight?.ownership = .refused
        XCTAssertFalse(hasGuide())
        session.preflight?.ownership = .presented
        session.safetyStop = true
        XCTAssertFalse(hasGuide())
        session.safetyStop = false
        XCTAssertTrue(session.record("ID-06", answer: "Confirmed blocked, lost or stolen", at: Date()))
        XCTAssertFalse(hasGuide())
        let pdf = try XCTUnwrap(PDFDocument(data: PilotPDF(session: session, at: Date()).data))
        XCTAssertFalse(pdf.string?.contains("Handover worksheet") == true)
    }

    func testPreviewIsMarkedOnEveryPage() throws {
        let session = Inspection(id: UUID(), created: Date(), scope: .full, secondPhone: true,
                                 model: "Simulator", os: "17", build: "1", simulator: true)
        let pdf = try XCTUnwrap(PDFDocument(data: PilotPDF(session: session, at: Date()).data))
        XCTAssertGreaterThan(pdf.pageCount, 1)
        for page in 0..<pdf.pageCount {
            let text = try XCTUnwrap(pdf.page(at: page)?.string)
            XCTAssertTrue(text.contains("DEVELOPMENT ONLY"))
            XCTAssertTrue(text.contains("SIMULATOR"))
        }
        XCTAssertTrue(pdf.string?.contains("HO-06") == true)
    }

    func testPinchRoundTripRemainsUnverified() async throws {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let store = InspectionStore(url: url)
        var session = pilot(scope: .full)
        let observation = PinchObservation(peak: 2, releasedPinch: true)
        session.pending = Date()
        session.finish(cells: [2, 5], reason: .interrupted, durationMS: 1500, at: Date(), pinch: observation)
        try await store.save(InspectionLibrary(active: session))
        let restored = try await store.load()
        let record = try XCTUnwrap(restored.active?.records.first)
        XCTAssertEqual(record.pinch, observation)
        XCTAssertEqual(record.attempt.outcome, .unverified(.interrupted))
        XCTAssertTrue(record.summary.contains("Unverified"))
    }

    func testRejectImpossiblePinchObservations() {
        var session = pilot(scope: .full)
        session.pending = Date()
        session.finish(cells: [1], reason: .interrupted, durationMS: 100, at: Date())
        for invalid in [PinchObservation(peak: -1), PinchObservation(peak: 1, releasedPinch: true)] {
            session.records[0].pinch = invalid
            XCTAssertThrowsError(try InspectionLibrary(active: session).validate())
        }
        var quick = pilot()
        quick.pending = Date()
        quick.finish(cells: [1], reason: .interrupted, durationMS: 100, at: Date(), pinch: PinchObservation(peak: 1))
        XCTAssertNil(quick.records[0].pinch)
        quick.records[0].pinch = PinchObservation(peak: 1)
        XCTAssertThrowsError(try InspectionLibrary(active: quick).validate())
    }

    func testPinchNeedsConcurrentContactsAndBothReleases() {
        var tracker = PinchTracker<Int>()
        let bounds = CGRect(x: 0, y: 0, width: 300, height: 300)
        let left = CGPoint(x: 30, y: 60), right = CGPoint(x: 230, y: 60)
        for id in 1...2 {
            tracker.update([id: left], ending: false, in: bounds)
            tracker.update([id: left], ending: true, in: bounds)
        }
        XCTAssertEqual(tracker.observation, PinchObservation(peak: 1))
        tracker.update([1: left, 2: right], ending: false, in: bounds)
        tracker.update([2: CGPoint(x: 120, y: 60)], ending: false, in: bounds)
        tracker.update([1: left], ending: true, in: bounds)
        XCTAssertEqual(tracker.observation, PinchObservation(peak: 2))
        tracker.update([2: CGPoint(x: 120, y: 60)], ending: true, in: bounds)
        XCTAssertTrue(tracker.observation.releasedPinch)
    }

    func testPinchRejectsReplacementAndOutOfBounds() {
        let bounds = CGRect(x: 0, y: 0, width: 300, height: 300)
        let left = CGPoint(x: 30, y: 60), right = CGPoint(x: 230, y: 60)
        let near = CGPoint(x: 120, y: 60)
        for replacement in [true, false] {
            var tracker = PinchTracker<Int>()
            tracker.update([1: left, 2: right], ending: false, in: bounds)
            tracker.update([2: near], ending: false, in: bounds)
            tracker.update([1: left], ending: true, in: bounds)
            if replacement {
                tracker.update([3: left], ending: false, in: bounds)
                tracker.update([3: left], ending: true, in: bounds)
            } else {
                tracker.update([2: CGPoint(x: -1, y: 60)], ending: false, in: bounds)
            }
            tracker.update([2: near], ending: true, in: bounds)
            XCTAssertFalse(tracker.observation.releasedPinch)
        }
    }

    func testRetryGapsStayOnSelectedDisplay() {
        var session = pilot()
        session.pending = Date()
        session.pendingScreen = .outer
        session.finish(cells: TouchGrid.cells.subtracting([0, 111]), reason: .timedOut, durationMS: 90000, at: Date())
        XCTAssertEqual(session.retryGaps(for: .outer), [0, 111])
        XCTAssertTrue(session.retryGaps(for: .inner).isEmpty)
        XCTAssertTrue(session.retryGaps(for: nil).isEmpty)
        session.pending = Date()
        session.pendingScreen = .inner
        session.finish(cells: TouchGrid.cells, reason: nil, durationMS: 5000, at: Date())
        XCTAssertTrue(session.retryGaps(for: .inner).isEmpty)
        XCTAssertEqual(session.retryGaps(for: .outer), [0, 111])
    }

    func testRetryNeverInheritsSamples() {
        var session = pilot()
        for cells: Set<Int> in [[1], [], [2]] {
            session.pending = Date()
            session.finish(cells: cells, reason: .interrupted, durationMS: 500, at: Date())
            if cells.isEmpty { XCTAssertEqual(session.retryGaps(for: nil), TouchGrid.cells.subtracting([1])) }
        }
        XCTAssertEqual(session.records.last?.cells, [2])
        XCTAssertEqual(session.retryGaps(for: nil), TouchGrid.cells.subtracting([2]))
        XCTAssertEqual(session.records.last?.attempt.outcome, .unverified(.interrupted))
    }

    func testRecoveryAndDeletion() async throws {
        let store = InspectionStore(url: URL.temporaryDirectory.appending(path: UUID().uuidString))
        var session = Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
                                 model: "Simulator", os: "17", build: "1", simulator: true)
        session.pending = Date()
        session.finish(cells: TouchGrid.cells, reason: nil, durationMS: 100, at: Date())
        session.pending = Date()
        try await store.save(InspectionLibrary(active: session))
        let recovered = try await store.load().active
        XCTAssertNil(recovered?.pending)
        XCTAssertEqual(recovered?.records.last?.reason, .interrupted)
        XCTAssertEqual(recovered?.records.first?.attempt.outcome, .unverified(.unavailable))
        let reloaded = try await store.load().active
        XCTAssertEqual(reloaded?.records.count, 2)
        XCTAssertEqual(reloaded?.snapshot(at: Date()).verdict, .pause)
        try await store.save(InspectionLibrary())
        let deleted = try await store.load().active
        XCTAssertNil(deleted)
    }
}
#endif
