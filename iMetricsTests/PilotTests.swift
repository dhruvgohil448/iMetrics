#if DEBUG
import XCTest
import PDFKit
@testable import iMetrics

final class PilotTests: XCTestCase {
    private func pilot() -> Inspection {
        Inspection(id: UUID(), created: Date(), scope: .quick, secondPhone: false,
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
