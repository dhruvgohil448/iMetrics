import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct ViewerReport: Identifiable {
    let id = UUID()
    let name: String
    let document: PDFDocument

    enum Issue: LocalizedError {
        case size, unreadable, locked, pages

        var errorDescription: String? {
            switch self {
            case .size: return "Choose a PDF up to 10 MB."
            case .unreadable: return "This file could not be opened. Check that it is a readable PDF in Files."
            case .locked: return "This PDF is locked. Choose an unlocked copy."
            case .pages: return "Choose a PDF with 1 to 100 pages."
            }
        }
    }

    static let limit = 10_000_000

    static func read(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while let chunk = try handle.read(upToCount: min(65536, limit + 1 - data.count)), !chunk.isEmpty {
            data.append(chunk)
            guard data.count <= limit else { throw Issue.size }
        }
        return data
    }

    init(name: String, data: Data) throws {
        guard data.count <= Self.limit else { throw Issue.size }
        guard let pdf = PDFDocument(data: data) else { throw Issue.unreadable }
        guard !pdf.isLocked else { throw Issue.locked }
        guard (1...100).contains(pdf.pageCount) else { throw Issue.pages }
        guard pdf.page(at: 0) != nil else { throw Issue.unreadable }
        self.name = name
        document = pdf
    }
}

struct ReportViewer: View {
    @State private var reports: [ViewerReport] = []
    @State private var selection: UUID?
    @State private var importing = false
    @State private var loading = false
    @State private var error: String?
    @State private var privacy = false

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    Button { importing = true } label: { Label("Open PDF", systemImage: "folder") }
                        .keyboardShortcut("o")
                        .disabled(loading || reports.count >= 5)
                    if loading { ProgressView("Opening PDF") }
                } footer: {
                    Text("Open up to five PDFs from Files. Close a document to remove it from this list. The original stays in Files.")
                }
                Section("Open reports") {
                    ForEach(reports) { report in
                        NavigationLink(value: report.id) {
                            Label(report.name, systemImage: "doc.text")
                        }
                    }
                }
            }
            .navigationTitle("Reports")
            .toolbar { Button("Privacy") { privacy = true } }
        } detail: {
            if let report = reports.first(where: { $0.id == selection }) {
                VStack(spacing: 0) {
                    Label("External PDF · Contents unverified", systemImage: "info.circle")
                        .font(.subheadline).padding(10)
                    ReportDocumentView(document: report.document).id(report.id)
                }
                .navigationTitle(report.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    Button("Close PDF") {
                        reports.removeAll { $0.id == report.id }
                        selection = reports.last?.id
                    }.keyboardShortcut("w")
                }
            } else {
                ContentUnavailableView("Review a report", systemImage: "doc.text.magnifyingglass",
                    description: Text("Choose a PDF in Reports. Hardware checks are available only in the iPhone development pilot."))
            }
        }
        .sheet(isPresented: $privacy) {
            NavigationStack {
                PrivacyNotice().toolbar { Button("Done") { privacy = false } }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
            guard case .success(let url) = result else {
                if case .failure(let issue) = result, (issue as NSError).code != NSUserCancelledError {
                    error = ViewerReport.Issue.unreadable.localizedDescription
                }
                return
            }
            loading = true
            Task { @MainActor in
                defer { loading = false }
                do {
                    let bytes = try await Task.detached(priority: .userInitiated) { try ViewerReport.read(url) }.value
                    let report = try ViewerReport(name: url.lastPathComponent, data: bytes)
                    reports.append(report)
                    selection = report.id
                } catch {
                    self.error = ((error as? ViewerReport.Issue) ?? .unreadable).localizedDescription
                }
            }
        }
        .alert("Couldn’t open report", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK") { error = nil }
        } message: { Text(error ?? "") }
    }
}

private struct ReportDocumentView: UIViewRepresentable {
    let document: PDFDocument
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.document = document
        view.autoScales = true
        return view
    }
    func updateUIView(_ uiView: PDFView, context: Context) {}
}
