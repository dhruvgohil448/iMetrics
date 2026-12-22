#if DEBUG
import SwiftUI

extension ReportSnapshot {
    func status(_ id: String) -> String {
        if concerns.contains(where: { $0.testID == id && $0.reason == "Conflicting attempts" }) {
            return "Conflicting evidence"
        }
        switch outcomes[id] {
        case .pass: return "Criterion observed"
        case .fail: return "Failed"
        case .warning: return "Warning"
        case .notApplicable: return "Not applicable"
        case .unverified(.skipped): return "Skipped"
        case .unverified(.denied): return "Declined"
        case .unverified(.offline): return "Offline"
        case .unverified(.timedOut): return "Timed out"
        case .unverified(.interrupted): return "Interrupted"
        default: return "Unverified"
        }
    }

    var recommendation: String {
        switch verdict {
        case .stop: return "Stop testing"
        case .doNotProceed: return "Do not proceed"
        case .pause: return "Pause before payment"
        case .review: return "Review findings"
        case .noIssueInTestedScope: return "No issue found in tested scope"
        }
    }
}

struct GuideList: View {
    @ObservedObject var model: PilotModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var remaining = false

    var body: some View {
        NavigationStack {
            if let session = model.session {
                let guides = Guide.selected(for: session)
                let report = session.snapshot(at: Date())
                List {
                    Section {
                        Toggle("Show unanswered only", isOn: $remaining)
                    } footer: {
                        Text("Record what you observed. Skips stay unverified. Repeating a check keeps each earlier answer.")
                    }
                    ForEach(GuideGroup.allCases, id: \.self) { group in
                        let filtered = guides.filter { guide in
                            guide.group == group &&
                            (!remaining || !session.observations.contains { $0.attempt.testID == guide.id }) &&
                            (search.isEmpty || guide.title.localizedCaseInsensitiveContains(search) ||
                             guide.id.localizedCaseInsensitiveContains(search))
                        }
                        if !filtered.isEmpty {
                            Section(group.rawValue) {
                                ForEach(filtered) { guide in
                                    let last = session.observations.last { $0.attempt.testID == guide.id }
                                    NavigationLink {
                                        GuideDetail(model: model, guide: guide)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(guide.title).font(.headline)
                                            Text(guide.id + " · " + (last == nil ? "Not recorded" : report.status(guide.id)))
                                                .font(.caption).foregroundStyle(Theme.muted)
                                        }
                                    }
                                    .accessibilityIdentifier("guide-" + guide.id)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Guided checks")
                .searchable(text: $search, prompt: "Search checks")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Stop for safety") { model.stopBeforeCapture(); dismiss() }
                            .foregroundStyle(.red)
                    }
                }
            }
        }
        .disabled(model.busy)
        .onChange(of: model.session?.stopped) { _, stopped in if stopped == true { dismiss() } }
        .onChange(of: model.error) { _, error in if error != nil { dismiss() } }
        .onChange(of: model.session?.observations.count) { _, _ in
            if let session = model.session, session.snapshot(at: Date()).verdict == .doNotProceed { dismiss() }
        }
    }
}

private struct GuideDetail: View {
    @ObservedObject var model: PilotModel
    let guide: Guide
    @Environment(\.dismiss) private var dismiss
    @State private var value = ""
    @State private var invalid = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InstrumentHero(art: .consent, eyebrow: guide.id, title: guide.title, detail: guide.instruction)
                if let session = model.session, let hint = Registry.profile(for: session.model)?.expectation(for: guide.id) {
                    InstrumentRow(title: "Expected configuration", symbol: "iphone", detail: hint).panel()
                }
                if guide.group == .controls {
                    Text("Pilot only. An observed response is recorded without a hardware pass.").font(.footnote)
                }
                Text(guide.source.displayName).font(.headline)
                if let url = guide.link {
                    Link(destination: url) {
                        InstrumentRow(title: guide.id == "ID-05" ? "Apple Check Coverage" : "Sanchar Saathi",
                                      symbol: "arrow.up.right.square", detail: "Opens the official site. Enter identifiers there only.")
                    }.panel()
                }
                if let range = guide.range {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField(guide.id == "BT-02" ? "Maximum capacity (%)" : "Cycle count", text: $value)
                            .keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        if invalid { Text("Enter a whole number from \(range.lowerBound) to \(range.upperBound).").foregroundStyle(.red) }
                        Button("Record value") {
                            guard value.count <= 6, value.allSatisfy({ $0.isNumber }), let number = Int(value),
                                  model.saveObservation(guide.id, value: number) else {
                                invalid = true
                                return
                            }
                            dismiss()
                        }.buttonStyle(.borderedProminent)
                        Text("This records a displayed value only. It cannot establish battery health.").font(.footnote)
                    }.panel()
                }
                VStack(spacing: 4) {
                    ForEach(guide.answers, id: \.label) { answer in
                        Button {
                            if model.saveObservation(guide.id, answer: answer.label) { dismiss() }
                        } label: {
                            HStack {
                                Text(answer.label).multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }
                            .frame(minHeight: 44).padding(.horizontal, 16).padding(.vertical, 6)
                            .background(answer.finding == .unsafe || answer.finding == .confirmedBlocker ? Theme.coral : Theme.surface,
                                        in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain).accessibilityLabel(answer.label)
                    }
                }
                if let session = model.session {
                    ObservationHistory(records: session.observations.filter { $0.attempt.testID == guide.id })
                }
            }.padding(16)
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Stop for safety") { model.stopBeforeCapture() }.foregroundStyle(.red)
        }
    }
}

struct ObservationHistory: View {
    let records: [GuidedRecord]
    var body: some View {
        ForEach(records.reversed()) { entry in
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.attempt.testID + " · " + entry.description).font(.headline)
                Text(entry.attempt.source.displayName + " · " + entry.attempt.observedAt.formatted())
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }
}
#endif
