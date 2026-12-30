#if DEBUG
import SwiftUI

struct ScopeView: View {
    enum Filter: String, CaseIterable { case critical = "Critical", selected = "Planned", omitted = "Outside plan" }
    let report: ReportSnapshot
    let session: Inspection
    @State private var filter = Filter.critical
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var entries: [TestDefinition] {
        Catalog.all.filter { test in
            guard query.isEmpty || test.name.localizedCaseInsensitiveContains(query) ||
                    test.id.localizedCaseInsensitiveContains(query) else { return false }
            switch filter {
            case .critical: return RiskEngine.critical.contains(test.id) && report.outcomes[test.id] != nil
            case .selected: return report.outcomes[test.id] != nil
            case .omitted: return report.omitted.contains(test.id)
            }
        }.sorted { priority($0.id) < priority($1.id) }
    }

    private func priority(_ id: String) -> Int {
        if let concern = report.concerns.filter({ $0.testID == id }).min(by: { $0.verdict.rawValue < $1.verdict.rawValue }) {
            return concern.verdict.rawValue * 2 + (report.attempts.contains { $0.testID == id } ? 0 : 1)
        }
        return 10
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Scope", selection: $filter) {
                        ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                } footer: {
                    Text("Development only · \(entries.count) checks. A recorded observation applies only to the stated criterion.")
                }
                ForEach(entries, id: \.id) { test in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Version \(test.definitionVersion) · \(test.mode.rawValue.capitalized)")
                                .font(.caption).foregroundStyle(Theme.muted)
                            if report.registryVersion == Registry.version,
                               let hint = Registry.profile(for: session.model)?.expectation(for: test.id) {
                                Text("Expected · " + hint).font(.subheadline.bold())
                            }
                            if let guide = Guide.recordable(for: session).first(where: { $0.id == test.id }) {
                                Text(guide.instruction)
                            }
                            if report.omitted.contains(test.id) {
                                Text(test.depth == .optional ? "Optional add-on excluded." : "Only included in Full.")
                            } else {
                                let actions = report.concerns.filter { $0.testID == test.id }
                                ForEach(actions.indices, id: \.self) { index in
                                    Text(actions[index].nextAction).font(.subheadline.weight(.medium))
                                }
                                let records = session.observations.filter { $0.attempt.testID == test.id }
                                ObservationHistory(records: records)
                                if test.id == "DS-01" {
                                    ForEach(session.displayHistory) { entry in
                                        Text(entry.summary + " · " + entry.observedAt.formatted())
                                    }
                                } else if test.id == "DS-07" {
                                    Text("In the touch grid, pinch two fingers together and lift both.")
                                    ForEach(session.records.reversed()) { record in
                                        if let pinch = record.pinch {
                                            Text((record.screen?.prefix ?? "") + pinch.summary)
                                            Text("Unverified · " + record.finished.formatted())
                                                .font(.caption).foregroundStyle(Theme.muted)
                                        }
                                    }
                                } else if test.id == "DS-06" {
                                    ForEach(session.records) { record in
                                        Text(record.summary + " · " + record.finished.formatted())
                                    }
                                }
                                if records.isEmpty {
                                    ForEach(report.attempts.filter { $0.testID == test.id }, id: \.id) { attempt in
                                        Text(attempt.source.displayName + " · " + attempt.observedAt.formatted())
                                            .font(.caption)
                                    }
                                }
                            }
                        }
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(test.name).font(.headline)
                            Text(test.id + " · " + status(test)).font(.subheadline).foregroundStyle(Theme.muted)
                        }
                    }
                }
                if entries.isEmpty { Text("No matching checks") }
            }
            .pilotListStyle()
            .navigationTitle("Inspection plan")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Name or check ID")
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func status(_ test: TestDefinition) -> String {
        if filter == .omitted { return "Outside plan" }
        if report.attempts.contains(where: { $0.testID == test.id }) { return report.status(test.id) }
        if Guide.recordable(for: session).contains(where: { $0.id == test.id }) || ["DS-01", "DS-06"].contains(test.id) {
            return "Unverified · No observation"
        }
        return report.planReason(test.id)
    }
}

struct FindingsPanel: View {
    let report: ReportSnapshot
    private var issues: [Concern] {
        var included = Set<String>()
        let ordered = report.concerns.sorted { $0.verdict.rawValue < $1.verdict.rawValue }
        return ordered.filter { concern in
            guard report.attempts.contains(where: { $0.testID == concern.testID }) else { return false }
            return included.insert(concern.testID).inserted
        }
    }
    var body: some View {
        if !issues.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Follow-up needed").font(.headline)
                ForEach(issues, id: \.testID) { issue in
                    let name = Catalog.all.first { $0.id == issue.testID }?.name ?? issue.testID
                    let status = issue.verdict == .doNotProceed ? "Purchase blocker" : report.status(issue.testID)
                    InstrumentRow(title: name + " · " + status, symbol: "exclamationmark.circle",
                                  detail: issue.testID + " · " + issue.nextAction,
                                  color: issue.verdict == .doNotProceed ? .red : .orange)
                }
            }.panel()
        }
    }
}
#endif
