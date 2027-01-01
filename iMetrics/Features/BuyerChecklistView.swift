import SwiftUI
import AuthenticationServices

struct BuyerChecklistView: View {
    @ObservedObject var access: PremiumAccess
    @Environment(\.scenePhase) private var phase
    @State private var checklist = BuyerChecklist(handover: false)
    private let store = ChecklistDraftStore()
    @State private var saveLocally = false
    @State private var loaded = false
    @State private var hasDraft = false
    @State private var otherDraft: BuyerChecklist?
    @State private var failedDraft: DraftSource?
    private enum DraftSource { case legacy, before, after }
    @State private var storageError: String?
    @State private var page = Page.home
    @CheckReduceMotion private var reduced
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.layoutDirection) private var direction
    @State private var backward = false
    @State private var clear = false
    @State private var editingNotes = false
    @State private var filter = BuyerChecklist.Filter.all
    @Namespace private var filterSelection
    private enum Page: Hashable { case home, consent, step(Int), review }

    private var section: Page {
        if case .step = page { return .step(0) }
        return page
    }

    private func move(to index: Int) {
        if case .step(let previous) = page { backward = index < previous }
        page = .step(index)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch page {
                    case .home:
                        if failedDraft != nil {
                            Text("Your saved notes couldn’t be opened. Unlock this phone and try again.")
                            Button("Try again") { restoreDraft() }
                            Button("Delete saved notes", role: .destructive) { clear = true }
                        } else if hasDraft {
                            resumePanel.id("saved")
                            let target = checklist.handover ? "Before purchase" : "After reset"
                            let detail = otherDraft.map { $0.stopped ? "Stopped for safety" : $0.summary } ?? "Start a separate checklist"
                            Button {
                                let previous = checklist
                                if let saved = otherDraft {
                                    checklist = saved
                                    saveLocally = true
                                    hasDraft = true
                                } else {
                                    hasDraft = false
                                    begin(!previous.handover)
                                }
                                otherDraft = previous
                            } label: {
                                InstrumentRow(title: target, symbol: "arrow.left.arrow.right",
                                              detail: detail,
                                              chevron: true)
                            }.buttonStyle(CheckPressStyle()).panel(12).accessibilityLabel(target)
                                .accessibilityValue(detail)
                        } else {
                            InspectionLaunchCard(begin: begin)
                        }
                        if hasDraft && failedDraft == nil {
                            Label("Share before erasing. A reset deletes local drafts.", systemImage: "info.circle")
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }

                    case .consent:
                        InstrumentHero(art: .shield, eyebrow: checklist.title, title: "Ask the owner first",
                                       detail: "Only the owner enters passwords. If the phone is hot, swollen or lifting apart, stop testing and charging.", compact: true)
                        if checklist.handover {
                            Text("Confirm the owner backed up and reset this same phone with permission.")
                        }
                        if hasDraft {
                            Label("Confirm the same phone and purchase.", systemImage: "iphone")
                        } else {
                            Toggle("Save progress on this iPhone", isOn: $saveLocally)
                            Text("Own phone only. Saved until deleted.")
                                .font(.footnote).foregroundStyle(Theme.muted)
                        }
                        Button("I have permission and see no danger") {
                            if checklist.followUp != nil { page = .review }
                            else if let next = checklist.nextUnanswered { move(to: next) }
                            else { page = .review }
                        }
                            .buttonStyle(.borderedProminent)
                        stopButton
                        Button("Back") { restoreDraft(); page = .home }
                    case .step(let index):
                        let step = checklist.steps[index]
                        ChecklistTrail(checklist: checklist, current: index, select: move).id("top")
                        let offset: CGFloat = (backward == (direction == .leftToRight)) ? -28 : 28
                        ZStack {
                            ChecklistStepCard(step: step)
                                .id(step.id)
                                .transition(reduced ? .identity : .asymmetric(
                                    insertion: .offset(x: offset).combined(with: .opacity), removal: .opacity))
                        }
                        .animation(reduced ? nil : .easeOut(duration: 0.23), value: index)
                        ForEach([BuyerChecklist.Answer.observed, .concern, .skipped], id: \.rawValue) { answer in
                            Button {
                                checklist.record(answer, for: step.id)
                                persistDraft()
                                if editingNotes || (answer == .concern && checklist.followUp != nil) {
                                    page = .review
                                } else if let next = checklist.nextUnanswered {
                                    move(to: next)
                                } else { page = .review }
                            } label: {
                                InstrumentRow(title: answer.rawValue,
                                              symbol: checklist.answers[step.id] == answer ? "circle.inset.filled" : "circle")
                            }.buttonStyle(CheckPressStyle()).panel(12)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 16) { stepActions }.fixedSize(horizontal: true, vertical: false)
                            VStack { stepActions }
                        }
                    case .review:
                        InstrumentHero(art: checklist.stopped ? .stop : .consent, eyebrow: checklist.title,
                                       title: checklist.stopped ? "Stop testing" : "Your notes",
                                       detail: checklist.stopped ? "Stop charging and testing. Seek qualified service." : checklist.summary, compact: true)
                        if !checklist.stopped, let warning = checklist.followUp {
                            Label(warning, systemImage: "exclamationmark.triangle.fill")
                                .font(.headline).padding().background(Theme.coral, in: RoundedRectangle(cornerRadius: 20))
                        }
                        Text("Personal notes only. Device and ownership unverified.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                        if let next = checklist.reviewTarget {
                            let step = checklist.steps[next]
                            let skipped = checklist.answers[step.id] == .skipped
                            let action = skipped ? "Revisit skipped check" : "Continue checklist"
                            Button {
                                editingNotes = skipped
                                move(to: next)
                            } label: {
                                InstrumentRow(title: action, symbol: skipped ? "arrow.uturn.backward" : "arrow.right.circle.fill",
                                              detail: step.title, chevron: true)
                            }.buttonStyle(CheckPressStyle()).panel(12)
                                .accessibilityLabel(action).accessibilityValue(step.title)
                        }
                        if !checklist.beforeResetGuide.isEmpty {
                            NavigationLink {
                                BeforeResetGuide(notes: checklist)
                            } label: {
                                InstrumentRow(title: "Before reset", symbol: "person.2",
                                              chevron: true)
                            }.buttonStyle(CheckPressStyle()).panel(12).accessibilityLabel("Before reset")
                        }
                        ShareLink(item: checklist.export) {
                            Label("Share checklist", systemImage: "square.and.arrow.up")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
                        }.buttonStyle(CheckPressStyle())
                        if access.unlocked {
                            ShareLink(item: BuyerNotesPDF(checklist), preview: SharePreview("Buyer notes")) {
                                Label("Share PDF", systemImage: "doc.richtext")
                            }
                        } else {
                            NavigationLink("Premium PDF export") { PremiumView(access: access) }
                        }
                        reviewItems
                        if hasDraft && storageError == nil {
                            Button("Done") {
                                filter = .all
                                editingNotes = false
                                page = .home
                            }.frame(minHeight: 44).accessibilityLabel("Save and return home")
                        }
                        Button("Clear and finish", role: .destructive) { clear = true }
                    }
                }
                .controlSize(.large)
                .frame(maxWidth: 580, alignment: .leading)
                .padding(Theme.margin)
            }
            .id(section)
            .onChange(of: checklist.handover) { _, _ in
                if page == .home && hasDraft { proxy.scrollTo("saved", anchor: .top) }
            }
            .onChange(of: page) { _, next in
                if case .step(let index) = next {
                    proxy.scrollTo("top", anchor: .top)
                    UIAccessibility.post(notification: .screenChanged, argument: checklist.steps[index].title)
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let storageError {
                VStack(alignment: .leading) {
                    Label(storageError, systemImage: "exclamationmark.triangle")
                    if page != .home && saveLocally {
                        Button("Retry saving") { persistDraft() }.frame(minHeight: 44)
                    }
                }.font(.subheadline).padding(12).background(Theme.coral)
            }
        }
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .onAppear { if !loaded { restoreDraft() } }
        .task {
            await access.checkCredential()
            await access.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: ASAuthorizationAppleIDProvider.credentialRevokedNotification)) { _ in
            access.signOut()
        }
        .onChange(of: phase) { _, state in
            if state == .active {
                Task {
                    await access.checkCredential()
                    await access.refresh()
                }
            }
        }
        .navigationTitle("iMetrics")
        .toolbar {
            if page == .home {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    NavigationLink { PrivacyNotice() } label: {
                        Image(systemName: "lock").frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel("Privacy")
                    NavigationLink { PremiumView(access: access) } label: {
                        Image(systemName: "person.crop.circle").frame(minWidth: 44, minHeight: 44)
                    }.accessibilityLabel("Premium & account")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete \(deletionTitle)? Shared copies will remain.", isPresented: $clear, titleVisibility: .visible) {
            Button("Delete notes", role: .destructive) {
                do {
                    switch failedDraft {
                    case .legacy: try store.discardLegacyDraft()
                    case .before: try store.clear(handover: false)
                    case .after: try store.clear(handover: true)
                    case nil:
                        if hasDraft || saveLocally { try store.clear(handover: checklist.handover) }
                    }
                    restoreDraft()
                    page = .home
                } catch {
                    storageError = "Couldn’t delete the saved notes. Try deleting again."
                }
            }
        }
    }

    private var resumePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(checklist.title, systemImage: "bookmark.fill")
                .contentTransition(reduced ? .identity : .opacity)
                .animation(reduced ? nil : .easeInOut(duration: 0.2), value: checklist.title)
                .font(.system(.title, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            if let warning = checklist.followUp {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("\(checklist.answers.count) of \(checklist.steps.count) answered")
                .font(.headline).monospacedDigit()
                .contentTransition(reduced ? .identity : .numericText())
                .animation(reduced ? nil : .easeOut(duration: 0.24), value: checklist.answers.count)
            HStack(spacing: 5) {
                ForEach(checklist.steps) { step in
                    Capsule()
                        .fill(Theme.solid.opacity(checklist.answers[step.id] == nil ? 0.14 : 1))
                        .frame(height: 7)
                }
            }
            .accessibilityHidden(true)
            .animation(reduced ? nil : .easeInOut(duration: 0.22), value: checklist.handover)
            if !checklist.stopped {
                let concerns = checklist.items(.concerns).count
                let skips = checklist.answers.values.filter { $0 == .skipped }.count
                if concerns > 0 || skips > 0 {
                    Text([concerns > 0 ? "\(concerns) to review" : nil, skips > 0 ? "\(skips) skipped" : nil]
                        .compactMap { $0 }.joined(separator: " · ")).font(.subheadline)
                }
            }
            Button {
                editingNotes = false
                filter = .all
                page = checklist.stopped ? .review : .consent
            } label: {
                Text(checklist.stopped ? "View stopped checklist" : "Resume checklist")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
            }.buttonStyle(CheckPressStyle())
            HStack(spacing: 12) {
                ShareLink(item: checklist.export) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 18)
                        .frame(minHeight: 48)
                        .inspectionGlass(in: Capsule())
                }.accessibilityLabel("Share saved notes")
                Spacer(minLength: 0)
                Button(role: .destructive) { clear = true } label: {
                    Image(systemName: "trash").frame(width: 48, height: 48)
                        .inspectionGlass(in: Circle())
                }
                .buttonStyle(CheckPressStyle())
                .accessibilityLabel("Delete saved notes")
            }
        }
        .padding(18)
        .foregroundStyle(Theme.solid)
        .background(LinearGradient(colors: [checklist.followUp == nil ? Theme.lilac : Theme.coral, Theme.surface],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: Theme.radius))
    }

    private var deletionTitle: String {
        switch failedDraft {
        case .legacy: "the unreadable original draft"
        case .before: "the unreadable before-purchase draft"
        case .after: "the unreadable after-reset draft"
        case nil: "“" + checklist.title + "” notes"
        }
    }

    private func restoreDraft() {
        loaded = true
        var source = DraftSource.legacy
        do {
            try store.migrateLegacyDraft()
            source = .before
            let before = try store.load(handover: false)
            source = .after
            let after = try store.load(handover: true)
            let current = before ?? after
            checklist = current ?? BuyerChecklist(handover: false)
            otherDraft = before == nil ? nil : after
            hasDraft = current != nil
            saveLocally = hasDraft
            editingNotes = false
            filter = .all
            failedDraft = nil
            storageError = nil
        } catch { failedDraft = source }
    }

    private func persistDraft() {
        guard saveLocally else { return }
        do {
            try store.save(checklist)
            hasDraft = true
            storageError = nil
        } catch {
            if checklist.stopped { try? store.clear(handover: checklist.handover) }
            storageError = "Latest changes couldn’t be saved. Keep the app open and retry or share your notes."
        }
    }

    private var reviewItems: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { filters }
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(4)
                    .inspectionGlass(in: Capsule(), interactive: false)
                VStack(alignment: .leading, spacing: 4) { filters }
                    .padding(4)
                    .inspectionGlass(in: RoundedRectangle(cornerRadius: 24), interactive: false)
            }
            let items = checklist.items(filter)
            if items.isEmpty {
                Text(filter == .concerns ? "No concerns recorded." : "No unchecked items.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                Button("Show all notes") { filter = .all }.frame(minHeight: 44)
            }
            ForEach(items) { step in
                let answer = checklist.answers[step.id]
                let detail = checklist.status(for: step)
                Button {
                    guard !checklist.stopped, let index = checklist.steps.firstIndex(where: { $0.id == step.id }) else { return }
                    editingNotes = true
                    move(to: index)
                } label: {
                    InstrumentRow(title: step.title, symbol: symbol(answer), detail: detail, chevron: !checklist.stopped)
                }
                .buttonStyle(CheckPressStyle())
                .accessibilityLabel(step.title).accessibilityValue(detail)
                .disabled(checklist.stopped)
                .transition(reduced ? .identity : .opacity)
            }
        }
        .animation(reduced ? nil : .spring(duration: 0.26, bounce: 0.08), value: filter)
        .panel(12)
    }

    private func symbol(_ answer: BuyerChecklist.Answer?) -> String {
        switch answer {
        case .observed: "eye.fill"
        case .concern: "exclamationmark.triangle.fill"
        case .skipped: "forward.end.fill"
        case nil: "circle.dashed"
        }
    }

    private var filters: some View {
        ForEach(BuyerChecklist.Filter.allCases, id: \.self) { option in
            Button {
                filter = option
            } label: {
                Text(option.rawValue).font(.subheadline.bold())
                    .padding(.horizontal, 10).frame(minHeight: 44)
                    .foregroundStyle(filter == option ? Theme.inverse : Theme.solid)
                    .background {
                        if filter == option {
                            RoundedRectangle(cornerRadius: type.isAccessibilitySize ? 16 : 22).fill(Theme.solid)
                                .matchedGeometryEffect(id: "filter", in: filterSelection)
                        }
                    }
            }
            .buttonStyle(CheckPressStyle())
            .accessibilityLabel(option.rawValue)
            .accessibilityValue(String(checklist.items(option).count))
            .accessibilityAddTraits(filter == option ? .isSelected : [])
        }
    }

    private func begin(_ handover: Bool) {
        saveLocally = false
        editingNotes = false
        filter = .all
        checklist = BuyerChecklist(handover: handover)
        page = .consent
    }

    @ViewBuilder private var stepActions: some View {
        Button(editingNotes ? "Back to notes" : "Review notes") { page = .review }
            .frame(minHeight: 44)
        stopButton
            .foregroundStyle(Theme.solid)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Theme.coral, in: Capsule())
    }

    private var stopButton: some View {
        Button("Stop for safety", role: .destructive) {
            filter = .all
            checklist.stop()
            persistDraft()
            page = .review
        }
    }
}

private struct ChecklistStepCard: View {
    let step: Handover.Step
    @Environment(\.accessibilityReduceTransparency) private var opaque

    private var cue: (symbol: String, tint: Color) {
        switch step.id {
        case "ID-01": ("list.bullet.rectangle", Theme.lilac)
        case "ID-04", "HO-06": ("doc.text", Theme.peach)
        case "PH-01": ("magnifyingglass", Theme.mint)
        case "DS-06": ("hand.draw", Theme.lilac)
        case "CA-01": ("camera", Theme.peach)
        case "AU-04": ("waveform", Theme.lilac)
        case "BT-02": ("battery.50", Theme.mint)
        case "HO-03": ("lock.open", Theme.mint)
        case "HO-04": ("building.2", Theme.lilac)
        case "BI-03": ("person.badge.key", Theme.mint)
        case "HO-05": ("iphone", Theme.peach)
        default: ("checklist", Theme.lilac)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: cue.symbol)
                    .font(.title2.weight(.medium))
                    .frame(width: 48, height: 48)
                    .background {
                        if opaque { Circle().fill(Theme.surface) }
                        else { Circle().fill(.regularMaterial) }
                    }
                    .overlay(Circle().stroke(.white.opacity(0.55)))
                    .accessibilityHidden(true)
                Text(step.title)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(step.instruction).font(.body).lineSpacing(2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.solid)
        .padding(20)
        .background(LinearGradient(colors: [cue.tint, Theme.surface],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 28))
    }
}

private struct BeforeResetGuide: View {
    let notes: BuyerChecklist

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                InstrumentHero(art: .shield, eyebrow: "Guidance only", title: "Keep your notes",
                               detail: BuyerChecklist.resetReminder)
                ShareLink(item: notes.export) {
                    Label("Share checklist", systemImage: "square.and.arrow.up")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
                }.buttonStyle(CheckPressStyle())
                ForEach(notes.beforeResetGuide) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title).font(.headline).accessibilityAddTraits(.isHeader)
                        Text(item.instruction).fixedSize(horizontal: false, vertical: true)
                    }.panel()
                }
                Label("iMetrics cannot verify a backup, sign out the seller or erase a phone.",
                      systemImage: "info.circle").font(.subheadline).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: 580, alignment: .leading)
            .padding(Theme.margin)
        }
        .background(Theme.background)
        .navigationTitle("Before reset")
        .navigationBarTitleDisplayMode(.inline)
    }
}
