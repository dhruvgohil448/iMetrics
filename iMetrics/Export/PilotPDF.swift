#if DEBUG
import SwiftUI
import PDFKit

struct PilotPDF: Identifiable {
    let id: UUID
    let data: Data

    init(session: Inspection, at date: Date, snapshot: ReportSnapshot? = nil) {
        let report = snapshot ?? session.snapshot(at: date)
        let plan = session.plan
        id = report.id
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            var y: CGFloat = 800
            var page = 0
            let heading: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 15),
                                                          .foregroundColor: UIColor.black]
            let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11),
                                                       .foregroundColor: UIColor.black]
            func row(_ text: String, bold: Bool = false) {
                let attributes = bold ? heading : body
                let height = ceil((text as NSString).boundingRect(
                    with: CGSize(width: 532, height: 700), options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attributes, context: nil).height) + 8
                if y + height > 748 {
                    context.beginPage()
                    page += 1
                    let origin = session.simulator ? "SIMULATOR" : "DEVICE PILOT"
                    let title = "iMetrics   /   DEVELOPMENT ONLY   /   \(origin)   /   \(page)"
                    (title as NSString).draw(at: CGPoint(x: 40, y: 30), withAttributes: heading)
                    ("Unvalidated preview. No buyer verdict or hardware certification." as NSString)
                        .draw(at: CGPoint(x: 40, y: 757), withAttributes: body)
                    y = 66
                }
                (text as NSString).draw(in: CGRect(x: 40, y: y, width: 532, height: height), withAttributes: attributes)
                y += height
            }
            row(report.verdict == .stop ? "Stop testing and charging. Seek qualified service." :
                    "Pause payment. Verify ownership, activation and handover.", bold: true)
            row("Pre-handover · \(report.scope.rawValue) · \(report.tested)/\(report.eligible) evaluated · \(report.omitted.count) omitted")
            row("Snapshot \(report.id) · \(date.ISO8601Format())")
            row("Started \(session.created.ISO8601Format()) · \(session.model) · iOS \(session.os) · build \(session.build)")
            row("Catalog \(report.catalogVersion) · Registry \(report.registryVersion) · Policy \(report.policyVersion)")
            if let consent = session.consent {
                row("Consent v\(consent.version) · \(consent.granted.ISO8601Format())")
            }
            if let preflight = session.preflight {
                row("Buyer observations · Identity: \(preflight.identity.rawValue) · Ownership: \(preflight.buying ? preflight.ownership.rawValue : "Not assessed")")
            }
            if session.safetyStop { row("PH-09 · Buyer reported a possible hazard. Stop testing.") }
            row("DS-06 v1 · App observations", bold: true)
            row("Only direct touches in the inset grid were counted. System edges were excluded.")
            for record in session.records {
                row("\(record.stopSource == .buyer ? "Buyer" : "App") · \(record.finished.ISO8601Format()) · \(record.summary) · \(record.durationMS.map { String($0) + " ms" } ?? "Duration unknown")")
            }
            row("Selected scope", bold: true)
            for test in Catalog.all where report.outcomes[test.id] != nil {
                let reason = plan.unavailable[test.id]?.label ?? "No evidence"
                let status: String
                if report.outcomes[test.id] == .warning {
                    status = test.id == "PH-09" ? "Warning · Buyer safety stop" : "Warning · Identity mismatch"
                } else if test.id == "ID-04", session.preflight?.buying == true, session.preflight?.ownership == .refused {
                    status = "Unverified · Seller refused"
                } else {
                    status = "Unverified · \(reason)"
                }
                row("\(test.id)   \(test.name)   /   \(test.mode.rawValue)   /   \(status)")
            }
            row("Outside selected scope", bold: true)
            row(report.omitted.joined(separator: ", "))
        }
    }
}

struct PDFPreview: UIViewRepresentable {
    let pdf: PilotPDF
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.document = PDFDocument(data: pdf.data)
        view.autoScales = true
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}
#endif
