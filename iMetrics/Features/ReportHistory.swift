#if DEBUG
import SwiftUI

struct ReportHistory: View {
    @ObservedObject var model: PilotModel
    let settings: () -> Void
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
            PilotPage(title: "Reports", subtitle: "Development only · Partial reports", settings: settings) { layout in
                let reports = matches
                List {
                    if model.library.history.isEmpty {
                        emptyArchive(layout)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else {
                        layout.pair {
                            HStack(spacing: 10) {
                                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                                TextField("Name, model or date", text: $search)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                if !search.isEmpty {
                                    Button { search = "" } label: {
                                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                                    }.accessibilityLabel("Clear search").buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52)
                            .background(Theme.surface, in: Capsule())
                            Toggle("Safety stops only", isOn: $safetyOnly)
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 16).frame(minHeight: 52)
                                .frame(maxWidth: layout.wide ? 260 : .infinity)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 26))
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                        if reports.isEmpty {
                            ContentUnavailableView("No matches", systemImage: "doc.text.magnifyingglass",
                                                   description: Text("Try a different name, model or date, or change the safety filter."))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                        ForEach(reports) { item in
                            NavigationLink {
                                ArchivedDetail(item: item)
                            } label: {
                                HStack(spacing: 14) {
                                    IconTile(symbol: item.report.verdict == .stop ? "exclamationmark.octagon" : "doc.text",
                                             color: item.report.verdict == .stop ? .red : Theme.solid)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(item.session.title).font(.headline)
                                        Text(item.session.modelLabel + " · " + item.session.created.formatted())
                                            .font(.subheadline).foregroundStyle(Theme.muted)
                                        Text(item.report.recommendation).font(.subheadline.weight(.medium))
                                            .padding(.horizontal, 12).padding(.vertical, 6)
                                            .background(item.report.verdict == .stop ? Theme.coral : Theme.yellow,
                                                        in: RoundedRectangle(cornerRadius: 16))
                                    }
                                }
                                .padding(.vertical, 8)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 18, bottom: 8, trailing: 18))
                            .listRowSeparator(.hidden)
                            .listRowBackground(RoundedRectangle(cornerRadius: Theme.radius).fill(Theme.surface))
                            .swipeActions {
                                Button("Delete", role: .destructive) { removing = item }
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .listRowSpacing(layout.gap)
                .contentMargins(.horizontal, layout.margin, for: .scrollContent)
                .contentMargins(.vertical, layout.spacing, for: .scrollContent)
                .scrollDismissesKeyboard(.interactively)
                .scrollContentBackground(.hidden)
                .pilotScrollEdgeSoftBottom()
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Delete the archived inspection?", isPresented: Binding(
                get: { removing != nil }, set: { if !$0 { removing = nil } }
            ), presenting: removing) { item in
                Button("Delete report", role: .destructive) { model.deleteArchive(item.id) }
            }
        }
    }

    private func emptyArchive(_ layout: PilotLayout) -> some View {
        let compact = layout.compactHeight
        let stack = layout.wide ? AnyLayout(HStackLayout(spacing: max(32, layout.divisionGap))) : AnyLayout(VStackLayout(spacing: compact ? 18 : 24))
        return stack {
            Sketch(subject: .archive)
                .frame(width: layout.wide ? 168 : compact ? 124 : 144, height: layout.wide ? 168 : compact ? 124 : 144)
                .frame(maxWidth: .infinity, minHeight: layout.wide ? 260 : compact ? 162 : 186)
                .background(Theme.lilac, in: RoundedRectangle(cornerRadius: 34))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 16) {
                Text("No reports yet").font(.title.bold()).tracking(-0.8).accessibilityAddTraits(.isHeader)
                Text("Archive an inspection from Home to keep a read-only copy here.")
                    .foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                Button {
                    model.tab = .home
                    model.page = .home
                } label: {
                    HStack {
                        Text("Go to Home").font(.headline)
                        Spacer()
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                    .padding(.horizontal, 22).frame(minHeight: 56)
                    .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
                }.buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, layout.wide ? 0 : 6)
        }
    }
}

struct ArchivedDetail: View {
    let item: ArchivedInspection
    @State private var showPlan = false
    @State private var pdf: PilotPDF?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.pilotCompactLandscape) private var compactLandscape

    var body: some View {
        GeometryReader { proxy in
            let layout = PilotLayout(width: proxy.size.width, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: proxy.size.width),
                                     compactLandscape: compactLandscape)
            List {
                Section {
                    layout.pair {
                        InstrumentHero(art: item.report.verdict.rawValue <= Verdict.doNotProceed.rawValue ? .stop : .pause,
                                       eyebrow: "Development only",
                                       title: item.report.recommendation,
                                       detail: item.report.verdict == .stop ? "Stop charging and seek service." : "Ownership and handover remain unverified.",
                                       compact: layout.compactLandscape)
                        CoveragePanel(report: item.report, compact: layout.compactLandscape)
                    }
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
            .pilotListStyle()
            .pilotScrollEdgeSoftBottom()
            .contentMargins(.horizontal, layout.margin, for: .scrollContent)
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle(item.session.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPlan) { ScopeView(report: item.report, session: item.session) }
        .sheet(item: $pdf) { preview in DevelopmentPreview(pdf: preview) }
    }

    private var critical: [Concern] {
        item.report.concerns.filter { RiskEngine.critical.contains($0.testID) }
    }
}
#endif
