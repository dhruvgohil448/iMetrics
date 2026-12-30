#if DEBUG
import SwiftUI
import PDFKit

struct PilotPDF: Identifiable {
    let id: UUID
    let data: Data
    let simulator: Bool
    let hasConsent: Bool

    init(session: Inspection, at date: Date, snapshot: ReportSnapshot? = nil) {
        let report = snapshot ?? session.snapshot(at: date)
        id = report.id
        simulator = session.simulator
        hasConsent = session.consent?.version == 1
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
                    ("Locally generated · Unsigned development preview · No hardware certification." as NSString)
                        .draw(at: CGPoint(x: 40, y: 757), withAttributes: body)
                    y = 66
                }
                (text as NSString).draw(in: CGRect(x: 40, y: y, width: 532, height: height), withAttributes: attributes)
                y += height
            }
            row(report.recommendation, bold: true)
            if report.verdict == .stop { row("Stop charging and testing. Seek qualified service.") }
            for concern in report.concerns where concern.verdict == .doNotProceed || concern.verdict == .stop || concern.reason == "Conflicting attempts" {
                row("\(concern.testID) · \(concern.reason) · \(concern.nextAction)")
            }
            row("Handover and activation are still unverified.")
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
            if !session.displayHistory.isEmpty {
                row("DS-01 v1 · Buyer observations", bold: true)
                for observation in session.displayHistory {
                    row(observation.observedAt.ISO8601Format() + " · " + observation.summary)
                }
            }
            if let date = session.thermalStopAt { row("BT-11 · App thermal stop · " + date.ISO8601Format()) }
            row("DS-06 v1 · App observations", bold: true)
            row("Only direct touches in the inset grid were counted. System edges were excluded.")
            for record in session.records {
                row("\(record.stopSource == .buyer ? "Buyer" : "App") · \(record.finished.ISO8601Format()) · \(record.summary) · \(record.durationMS.map { String($0) + " ms" } ?? "Duration unknown")")
            }
            if !session.observations.isEmpty {
                row("Guided observations", bold: true)
                for entry in session.observations {
                    let observation = entry.attempt
                    let provider = Guide.all.first { $0.id == observation.testID }?.link?.host
                    row("\(observation.testID) v\(entry.version) · \(observation.observedAt.ISO8601Format()) · \(observation.source.displayName) · \(entry.description)" + (provider.map { " · " + $0 } ?? ""))
                }
            }
            row("Selected scope", bold: true)
            for test in Catalog.all where report.outcomes[test.id] != nil {
                let reason = report.planReason(test.id)
                let status: String
                if report.attempts.contains(where: { $0.testID == test.id }) {
                    status = report.status(test.id)
                } else {
                    status = "Unverified · \(reason)"
                }
                row("\(test.id)   \(test.name)   /   \(test.mode.rawValue)   /   \(status)")
            }
            row("Outside selected scope", bold: true)
            row(report.omitted.joined(separator: ", "))
            if Handover.available(for: session, report: report) {
                y = bounds.height
                row("Handover worksheet", bold: true)
                row("Blank manual record · Separate from inspection results · All items unverified")
                row("Report \(report.id) · Confirm device identity independently.")
                row("Keep this copy outside the inspected phone. Resolve concerns before payment. Never write passwords or private identifiers here.")
                func section(_ title: String, _ steps: [Handover.Step]) {
                    row(title, bold: true)
                    for step in steps {
                        row(step.id + "   " + step.title + "    [  ] Observed    [  ] Concern    [  ] Unverified")
                        row(step.instruction)
                    }
                }
                section("Before reset", Handover.before)
                section("After reset · separate record", Handover.after)
                row("Observation date ___________________    Leave any uncertain item unverified.")
            }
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
