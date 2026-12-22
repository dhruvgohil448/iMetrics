#if DEBUG
import SwiftUI

struct ReportHistory: View {
    @ObservedObject var model: PilotModel
    @State private var search = ""
    @State private var safetyOnly = false
    @State private var removing: ArchivedInspection?

    private var matches: [ArchivedInspection] {
        model.library.history.filter { item in
            let session = item.session
            let fields = [session.title, session.modelLabel, session.deviceDetails?.summary ?? "", session.created.formatted(),
                          session.created.ISO8601Format()]
            return (!safetyOnly || item.report.verdict == .stop) &&
                (search.isEmpty || fields.contains { $0.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Safety stops only", isOn: $safetyOnly)
                } header: {
                    Text("Development only · Partial reports")
                }
                if matches.isEmpty {
                    ContentUnavailableView {
                        Label(model.library.history.isEmpty ? "No reports yet" : "No matches",
                              systemImage: "doc.text.magnifyingglass")
                    } description: {
                        Text(model.library.history.isEmpty ? "Archive an inspection from Home to keep a read-only copy here." : "Try a different name, model or date.")
                    } actions: {
                        if model.library.history.isEmpty {
                            Button("Go to Home") { model.tab = .home; model.page = .home }
                                .buttonStyle(.borderedProminent)
                        }
                    }.listRowBackground(Color.clear)
                }
                ForEach(matches) { item in
                    NavigationLink {
                        ArchivedDetail(item: item)
                    } label: {
                        VStack(alignment: .leading, spacing: Theme.spacing) {
                            Text(item.session.title).font(.headline)
                            Text(item.session.modelLabel)
                            Text(item.session.created.formatted()).font(.subheadline)
                            Label(item.report.recommendation,
                                  systemImage: item.report.verdict == .stop ? "exclamationmark.octagon" : "questionmark.circle")
                        }
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) { removing = item }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Reports")
            .searchable(text: $search, prompt: "Name, model or date")
            .confirmationDialog("Delete the archived inspection?", isPresented: Binding(
                get: { removing != nil }, set: { if !$0 { removing = nil } }
            ), presenting: removing) { item in
                Button("Delete report", role: .destructive) { model.deleteArchive(item.id) }
            }
        }
    }
}

struct ArchivedDetail: View {
    let item: ArchivedInspection
    @State private var showPlan = false
    @State private var pdf: PilotPDF?

    var body: some View {
        List {
            Section {
                InstrumentHero(art: item.report.verdict.rawValue <= Verdict.doNotProceed.rawValue ? .stop : .pause,
                               eyebrow: "Development only",
                               title: item.report.recommendation,
                               detail: item.report.verdict == .stop ? "Stop charging and seek service." : "Ownership and handover remain unverified.")
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section {
                CoveragePanel(report: item.report)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section("Read-only snapshot") {
                Button("Review inspection plan") { showPlan = true }
                InstrumentRow(title: item.session.modelLabel + " · iOS " + item.session.os, symbol: "iphone",
                              detail: "Archived " + item.report.generatedAt.formatted())
                Button {
                    pdf = PilotPDF(session: item.session, at: item.report.generatedAt, snapshot: item.report)
                } label: {
                    InstrumentRow(title: "Preview development PDF", symbol: "doc.richtext", chevron: true)
                }
            }
            if let details = item.session.deviceDetails, !details.summary.isEmpty || details.askingPrice != nil {
                Section("Buyer-entered details") {
                    if !details.summary.isEmpty { Text(details.summary) }
                    if let amount = details.askingPrice { Text(amount.formatted(.currency(code: details.currency))) }
                }
            }
            if !item.session.observations.isEmpty {
                Section("Guided observations") {
                    ObservationHistory(records: item.session.observations)
                }
            }
            if !item.session.displayHistory.isEmpty {
                Section("Buyer display observations") {
                    ForEach(item.session.displayHistory) { entry in
                        Text(entry.summary + " · " + entry.observedAt.formatted())
                    }
                }
            }
            Section("Touch history") {
                if item.session.records.isEmpty { Text("No touch attempts").foregroundStyle(Theme.muted) }
                ForEach(item.session.records) { record in
                    Text(record.summary)
                    Text(record.finished.formatted()).font(.subheadline)
                }
            }
            Section("Critical findings") {
                ForEach(critical.indices, id: \.self) { index in
                    let reason = critical[index]
                    Text("\(reason.testID) · \(reason.reason)\n\(reason.nextAction)")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(item.session.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlan) { ScopeView(report: item.report, session: item.session) }
        .sheet(item: $pdf) { preview in
            NavigationStack {
                PDFPreview(pdf: preview).toolbar { Button("Done") { pdf = nil } }
            }
        }
    }

    private var critical: [Concern] {
        item.report.concerns.filter { RiskEngine.critical.contains($0.testID) }
    }
}
#endif
