#if DEBUG
import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct DevelopmentFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    private let data: Data

    init?(_ preview: PilotPDF) {
        guard preview.hasConsent, !preview.simulator, let document = PDFDocument(data: preview.data),
              (1...100).contains(document.pageCount), preview.data.count <= ViewerReport.limit else { return nil }
        data = preview.data
    }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct DevelopmentPreview: View {
    let pdf: PilotPDF
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var exporting = false
    @State private var notice: String?
    @State private var file: DevelopmentFile?

    var body: some View {
        NavigationStack {
            PDFPreview(pdf: pdf)
                .navigationTitle("Development preview")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 8) {
                        if let notice { Text(notice).font(.footnote) }
                        if pdf.simulator || PilotModel.device.simulator {
                            Text("Simulator · Preview only").font(.footnote)
                        } else if !pdf.hasConsent {
                            Text("Preview only · Current permission missing").font(.footnote)
                        } else {
                            Button("Save development PDF") { confirming = true }
                                .buttonStyle(.borderedProminent).controlSize(.large)
                        }
                    }.frame(maxWidth: .infinity).padding(12).background(.regularMaterial)
                }
                .confirmationDialog("Save this development copy?", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Save to Files") {
                        notice = nil
                        guard let document = DevelopmentFile(pdf) else {
                            notice = "Cannot save this preview. Check that the PDF is readable and within 100 pages and 10 MB."
                            return
                        }
                        file = document
                        exporting = true
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Includes device model, dates and inspection observations. The private title, asking price and buyer-entered device details are omitted. Save only with permission. The copy may sync and stays in Files after you delete the inspection.")
                }
                .fileExporter(isPresented: $exporting, document: file, contentType: .pdf,
                              defaultFilename: "iMetrics-Development") { result in
                    switch result {
                    case .success: notice = "Development PDF saved. Transfer it to your iPad to open it there."
                    case .failure(let error):
                        notice = (error as? CocoaError)?.code == .userCancelled ? nil : "Couldn’t save the PDF. Try another location."
                    }
                    file = nil
                }
        }
    }
}
#endif
