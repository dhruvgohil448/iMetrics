import SwiftUI

struct BuyerChecklistView: View {
    @State private var checklist = BuyerChecklist(handover: false)
    @State private var page = Page.home
    @State private var clear = false
    private enum Page: Hashable { case home, consent, step(Int), review }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch page {
                case .home:
                    InstrumentHero(art: .phone, eyebrow: "Manual buyer checklist", title: "Check before you buy",
                                   detail: "Use this phone to guide a used iPhone purchase. No sign-in or automated tests.")
                    Button("Before purchase") { begin(false) }.buttonStyle(.borderedProminent)
                    Button("After reset") { begin(true) }.buttonStyle(.bordered)
                    Text("Keep the two records separate. Share your notes before closing the app or resetting the phone.")
                    NavigationLink("Privacy") { PrivacyNotice() }
                case .consent:
                    InstrumentHero(art: .shield, eyebrow: checklist.title, title: "Ask the owner first",
                                   detail: "Only the owner should enter credentials. Stop testing and charging if the phone is swollen, unusually hot or lifting apart.")
                    if checklist.handover {
                        Text("Only continue after the owner has backed up and reset the phone with permission. Confirm it is the same device independently.")
                    }
                    Button("I have permission and see no danger") { page = .step(0) }
                        .buttonStyle(.borderedProminent)
                    stopButton
                    Button("Back") { page = .home }
                case .step(let index):
                    let step = checklist.steps[index]
                    InstrumentHero(art: .touch, eyebrow: "\(checklist.title) · \(index + 1) of \(checklist.steps.count)",
                                   title: step.title, detail: step.instruction)
                    ForEach([BuyerChecklist.Answer.observed, .concern, .skipped], id: \.rawValue) { answer in
                        Button {
                            checklist.record(answer, for: step.id)
                            if let next = checklist.steps.firstIndex(where: { checklist.answers[$0.id] == nil }) {
                                page = .step(next)
                            } else { page = .review }
                        } label: {
                            InstrumentRow(title: answer.rawValue,
                                          symbol: checklist.answers[step.id] == answer ? "circle.inset.filled" : "circle")
                        }.buttonStyle(.plain).panel(12)
                    }
                    Button("Review notes") { page = .review }
                    stopButton
                case .review:
                    InstrumentHero(art: checklist.stopped ? .stop : .consent, eyebrow: checklist.title,
                                   title: checklist.stopped ? "Stop testing" : "Your notes",
                                   detail: checklist.stopped ? "Stop charging and testing. Seek qualified service." : checklist.summary)
                    Text("Manual observations only. Hardware, ownership and handover remain unverified.")
                    ShareLink(item: checklist.export) { Label("Share checklist", systemImage: "square.and.arrow.up") }
                        .buttonStyle(.borderedProminent)
                    ForEach(checklist.steps) { step in
                        Button {
                            if let index = checklist.steps.firstIndex(where: { $0.id == step.id }) { page = .step(index) }
                        } label: {
                            InstrumentRow(title: step.title, symbol: "list.bullet",
                                          detail: (checklist.answers[step.id] ?? .skipped).rawValue, chevron: !checklist.stopped)
                        }.buttonStyle(.plain).disabled(checklist.stopped)
                    }
                    Button("Clear and finish", role: .destructive) { clear = true }
                }
            }
            .controlSize(.large)
            .frame(maxWidth: 580, alignment: .leading)
            .padding(Theme.margin)
        }
        .id(page)
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .navigationTitle("iMetrics")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete these notes? Shared copies will remain.", isPresented: $clear, titleVisibility: .visible) {
            Button("Delete notes", role: .destructive) {
                checklist = BuyerChecklist(handover: false)
                page = .home
            }
        }
    }

    private func begin(_ handover: Bool) {
        checklist = BuyerChecklist(handover: handover)
        page = .consent
    }

    private var stopButton: some View {
        Button("Stop for safety", role: .destructive) {
            checklist.stop()
            page = .review
        }
    }
}
