import UIKit
import CoreTransferable
import UniformTypeIdentifiers

struct BuyerNotesPDF: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.data }
            .suggestedFileName("iMetrics-buyer-notes.pdf")
    }

    init(_ notes: BuyerChecklist) {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        data = UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            context.beginPage()
            var y: CGFloat = 42
            func line(_ text: String, _ font: UIFont, _ color: UIColor = .black) {
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let bounds = (text as NSString).boundingRect(with: CGSize(width: 528, height: 2000),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil)
                let height = ceil(bounds.height) + 4
                if y + height > 750 { context.beginPage(); y = 42 }
                (text as NSString).draw(in: CGRect(x: 42, y: y, width: 528, height: height), withAttributes: attributes)
                y += height
            }
            line("iMetrics · Manual buyer notes", .boldSystemFont(ofSize: 14))
            line(notes.title, .boldSystemFont(ofSize: 26))
            line(notes.summary, .systemFont(ofSize: 15))
            if notes.stopped { line("STOP · Safety concern reported", .boldSystemFont(ofSize: 16), .red) }
            if let followUp = notes.followUp { line(followUp, .boldSystemFont(ofSize: 13)) }
            line("No automated checks. Hardware, ownership and handover remain unverified.", .systemFont(ofSize: 12))
            for step in notes.steps {
                y += 12
                line(step.id + " · " + step.title + " — " + notes.status(for: step), .boldSystemFont(ofSize: 14))
                line(step.instruction, .systemFont(ofSize: 12), .darkGray)
            }
            if !notes.beforeResetGuide.isEmpty {
                y += 14
                line("Before reset · Guidance only", .boldSystemFont(ofSize: 16))
                line(BuyerChecklist.resetReminder, .systemFont(ofSize: 12))
                for item in notes.beforeResetGuide {
                    line(item.title, .boldSystemFont(ofSize: 14))
                    line(item.instruction, .systemFont(ofSize: 12))
                }
            }
        }
    }
}
