import XCTest
import UIKit
@testable import iMetrics

final class ReportViewerTests: XCTestCase {
    func testReadKeepsOriginalIntact() throws {
        let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 300, height: 300)).pdfData { context in
            context.beginPage()
            context.beginPage()
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let report = try ViewerReport(name: "Review", data: ViewerReport.read(url))
        XCTAssertEqual(report.document.pageCount, 2)
        XCTAssertEqual(try Data(contentsOf: url), data)
    }

    func testInvalidAndOversizedFiles() throws {
        XCTAssertThrowsError(try ViewerReport(name: "Not a PDF", data: Data("invalid".utf8)))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data(count: ViewerReport.limit + 1).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertThrowsError(try ViewerReport.read(url)) { error in
            XCTAssertEqual(error as? ViewerReport.Issue, .size)
        }
    }
}
