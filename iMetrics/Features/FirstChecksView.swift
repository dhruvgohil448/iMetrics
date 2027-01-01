#if DEBUG
import SwiftUI

struct FirstChecksView: View {
    @ObservedObject var model: PilotModel
    let session: Inspection
    let layout: PilotLayout
    let startTouch: () -> Void
    let skipTouch: () -> Void
    @CheckReduceMotion private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var returned = false

    var body: some View {
        let progress = FirstChecks(session)
        let question = progress.question
        VStack(alignment: .leading, spacing: layout.spacing) {
            HStack {
                Button("All checks", systemImage: "square.grid.2x2") { model.page = .overview }
                    .frame(minHeight: 44)
                Spacer()
                Button("Stop for safety", role: .destructive) { model.stopBeforeCapture() }.frame(minHeight: 44)
            }.font(.subheadline.weight(.semibold))
            layout.pair {
                VStack(alignment: .leading, spacing: 14) {
                    if question != nil {
                        Text("First checks · \(progress.recorded + 1) of \(progress.questions.count)")
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 6) {
                            ForEach(progress.questions.indices, id: \.self) { i in
                                Capsule().fill(Theme.solid.opacity(i <= progress.recorded ? 0.9 : 0.16))
                                    .frame(height: 5)
                            }
                        }.accessibilityHidden(true)
                    } else {
                        Label("Hands-on check · 90 sec", systemImage: "hand.draw").font(.headline)
                    }
                    Text(progress.title).font(.title.bold()).tracking(-0.6)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(progress.instruction).font(.body).fixedSize(horizontal: false, vertical: true)
                    if question?.id == "ID-01" {
                        if let claimed = session.deviceDetails?.summary, !claimed.isEmpty {
                            Text("You entered · " + claimed).font(.subheadline.bold())
                        }
                        if returned { Text("Back from Settings? Choose what you saw.").font(.subheadline.bold()) }
                    }
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(question == nil ? Theme.lilac : Theme.mint, in: RoundedRectangle(cornerRadius: Theme.radius))
                VStack(spacing: 8) {
                    if let question {
                        ForEach(question.answers, id: \.label) { answer in
                            Button {
                                _ = model.saveObservation(question.id, answer: answer.label)
                            } label: {
                                HStack {
                                    Text(answer.label).multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: answer.outcome == .unverified(.skipped) ? "forward.end" : "arrow.right")
                                        .accessibilityHidden(true)
                                }
                                .padding(.horizontal, 18).padding(.vertical, 10).frame(minHeight: 50)
                                .background(answer.finding == .unsafe ? Theme.coral : Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                            }.buttonStyle(CheckPressStyle())
                        }
                    } else {
                        if progress.skipped > 0 {
                            Text("\(progress.skipped) skipped · Revisit in Guided checks").font(.footnote)
                        }
                        Button("Start touch check", action: startTouch)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
                        Button("Skip touch check", action: skipTouch).frame(minHeight: 44)
                    }
                    Button("Pause") { model.switchTab(.home) }.frame(minHeight: 44)
                }
            }
            .id(question?.id ?? "touch")
            .transition(reduced ? .identity : .asymmetric(insertion: .offset(x: 24).combined(with: .opacity), removal: .opacity))
        }
        .animation(reduced ? nil : .easeOut(duration: 0.2), value: question?.id)
        .onChange(of: phase) { _, next in if next == .background { returned = true } }
        .onChange(of: question?.id) { _, _ in
            returned = false
            UIAccessibility.post(notification: .screenChanged, argument: progress.title)
        }
    }
}
#endif
