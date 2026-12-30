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
    private enum Filter: String, CaseIterable {
        case all = "All", remaining = "Unanswered", skipped = "Skipped"
    }
    @State private var filter = Filter.all

    var body: some View {
        NavigationStack {
            if let session = model.session {
                let guides = GuideProgress.questions(for: session)
                let report = session.snapshot(at: Date())
                let visible = guides.filter { guide in
                    let last = session.observations.last { $0.attempt.testID == guide.id }
                    guard search.isEmpty || guide.title.localizedCaseInsensitiveContains(search) ||
                            guide.id.localizedCaseInsensitiveContains(search) else { return false }
                    switch filter {
                    case .all: return true
                    case .remaining: return last == nil
                    case .skipped: return last?.attempt.outcome == .unverified(.skipped)
                    }
                }
                List {
                    Section {
                        Picker("Filter checks", selection: $filter) {
                            ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.segmented)
                    } footer: {
                        Text("Skips stay unverified. Repeating a check keeps each earlier answer.")
                    }
                    if visible.isEmpty {
                        ContentUnavailableView(search.isEmpty ? (filter == .skipped ? "No skipped checks" : "No unanswered checks") : "No matches",
                                               systemImage: "list.bullet", description: Text("Choose All or clear your search to see more checks."))
                    }
                    ForEach(GuideGroup.allCases, id: \.self) { group in
                        let filtered = visible.filter { $0.group == group }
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
                .pilotListStyle()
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

struct GuidedWalkthrough: View {
    @ObservedObject var model: PilotModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var saved: String?

    var body: some View {
        NavigationStack {
            if let session = model.session {
                let progress = GuideProgress(session)
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(progress.summary).font(.subheadline.bold()).monospacedDigit()
                        ProgressView(value: Double(progress.recorded), total: Double(max(1, progress.total)))
                            .tint(Theme.solid).accessibilityLabel("Guided responses")
                        if let saved {
                            Text(saved).font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }.frame(maxWidth: 700, alignment: .leading).padding(.horizontal).padding(.vertical, 8).frame(maxWidth: .infinity)
                    if let guide = progress.next {
                        GuideDetail(model: model, guide: guide, sequential: true)
                            .id(guide.id)
                            .transition(reduced ? .identity : .opacity)
                    } else {
                        ScrollView {
                            VStack(spacing: 18) {
                                InstrumentHero(art: .consent, eyebrow: "Guided checks", title: "Responses saved",
                                               detail: "Review any warnings and skipped checks before deciding. You can revisit answers in Guided checks.")
                                Button("Review inspection") { dismiss() }
                                    .buttonStyle(.borderedProminent).controlSize(.large)
                            }.padding()
                        }
                    }
                }
                .animation(reduced ? nil : .easeOut(duration: 0.2), value: progress.recorded)
                .background(Theme.background)
                .navigationTitle("Guide")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(progress.next == nil ? "Done" : "Pause") { dismiss() }
                    }
                }
            }
        }
        .disabled(model.busy)
        .interactiveDismissDisabled(model.busy)
        .onChange(of: model.error) { _, error in if error != nil { dismiss() } }
        .onChange(of: model.session?.observations.last?.id) { _, _ in
            guard let session = model.session, let last = session.observations.last else { return }
            if session.stopped || session.snapshot(at: Date()).verdict == .doNotProceed || last.attempt.finding != nil {
                dismiss()
                return
            }
            let previous = Guide.all.first { $0.id == last.attempt.testID }?.title ?? last.attempt.testID
            saved = "Saved · " + previous + " · " + last.description
            if let next = GuideProgress(session).next {
                UIAccessibility.post(notification: .screenChanged, argument: next.title)
            }
        }
        .onChange(of: model.session?.stopped) { _, stopped in if stopped == true { dismiss() } }
    }
}

private struct GuideDetail: View {
    @ObservedObject var model: PilotModel
    let guide: Guide
    var sequential = false
    @Environment(\.dismiss) private var dismiss
    @State private var value = ""
    @State private var invalid = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InstrumentHero(art: .consent, eyebrow: sequential ? guide.group.rawValue : guide.id,
                               title: guide.title, detail: guide.instruction)
                if let session = model.session, let hint = Registry.profile(for: session.model)?.expectation(for: guide.id) {
                    InstrumentRow(title: "Expected configuration", symbol: "iphone", detail: hint).panel()
                }
                if guide.group == .controls {
                    Text("Pilot only. An observed response is recorded without a hardware pass.").font(.footnote)
                }
                Text(sequential ? guide.id + " · " + guide.source.displayName : guide.source.displayName).font(.headline)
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
                                  model.saveObservation(guide.id, value: number, guided: sequential) else {
                                invalid = true
                                return
                            }
                            if !sequential { dismiss() }
                        }.buttonStyle(.borderedProminent)
                        Text("This records a displayed value only. It cannot establish battery health.").font(.footnote)
                    }.panel()
                }
                if let checklist = ReviewChecklist(rawValue: guide.id), let session = model.session {
                    ReviewChecklistForm(checklist: checklist, identifier: session.model) { summary in
                        if model.saveObservation(guide.id, answer: summary, guided: sequential), !sequential { dismiss() }
                    }
                }
                VStack(spacing: 4) {
                    ForEach(guide.answers, id: \.label) { answer in
                        Button {
                            if model.saveObservation(guide.id, answer: answer.label, guided: sequential), !sequential { dismiss() }
                        } label: {
                            HStack {
                                Text(answer.label).multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: sequential ? "arrow.right" : "arrow.up.right")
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
            }.pilotSheetContent()
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Stop for safety") { model.stopBeforeCapture() }.foregroundStyle(.red)
        }
    }
}

private struct ReviewChecklistForm: View {
    let checklist: ReviewChecklist
    let identifier: String
    let save: (String) -> Void
    @State private var selections: [String: ReviewChecklist.Response] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(checklist.fields(for: identifier), id: \.self) { key in
                LabeledContent(key) {
                    Picker(key, selection: Binding(
                        get: { selections[key] ?? .unchecked },
                        set: { selections[key] = $0 }
                    )) {
                        ForEach(ReviewChecklist.Response.allCases, id: \.self) { response in
                            Text(response.rawValue).tag(response)
                        }
                    }.pickerStyle(.menu).frame(minHeight: 44)
                }
            }
            Button("Save observations") {
                save(checklist.summary(for: identifier, selections: selections))
            }.buttonStyle(.borderedProminent)
                .disabled(!selections.values.contains { $0 != .unchecked })
        }.panel()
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
