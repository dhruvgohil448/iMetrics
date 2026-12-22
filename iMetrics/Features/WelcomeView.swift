#if DEBUG
import SwiftUI

struct PilotEntry: View {
    @AppStorage("completedWelcomeV1") private var completed = false
    @State private var finishedTourTest = false

    var body: some View {
        let environment = ProcessInfo.processInfo.environment
        let testing = environment["IMETRICS_UI_TEST"] != nil
        if testing ? (environment["IMETRICS_TOUR"] == nil || finishedTourTest) : completed {
            PilotView()
        } else {
            WelcomeView {
                if testing { finishedTourTest = true } else { completed = true }
            }
        }
    }
}

struct WelcomeView: View {
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var index = 0
    private struct Step {
        let title: String
        let copy: String
        let art: Sketch.Subject
        let color: Color
    }
    private let steps = [
        Step(title: "Welcome to iMetrics", copy: "Buying a used iPhone? Choose Quick for the essentials or Full for a closer look at the hardware.", art: .quick, color: Theme.peach),
        Step(title: "Start with permission", copy: "Ask the owner before testing. Leave passwords to them. If you notice swelling or unusual heat, stop the inspection.", art: .safe, color: Theme.mint),
        Step(title: "Know what’s verified", copy: "Review observations and missing checks before you decide. This development pilot keeps inspections on this phone. A sensor reading alone can’t prove a part works.", art: .archive, color: Theme.lilac)
    ]

    var body: some View {
        let step = steps[index]
        VStack(spacing: 0) {
            HStack {
                Label("iMetrics", systemImage: "waveform").font(.headline)
                Spacer()
                Button("Skip tour", action: finish).frame(minHeight: 44)
            }.padding(.horizontal, 22)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ZStack {
                        Circle().fill(Theme.surface.opacity(0.45)).padding(25)
                        Sketch(subject: step.art).padding(32)
                    }
                    .frame(maxWidth: .infinity).frame(height: 250)
                    .background(step.color, in: RoundedRectangle(cornerRadius: 36))
                    .accessibilityHidden(true)
                    Text(step.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(step.copy).font(.title3).foregroundStyle(Theme.muted).lineSpacing(3)
                }.padding(22).id(index)
                    .transition(reduced ? .identity : .opacity.combined(with: .offset(y: 12)))
            }
            HStack(spacing: 8) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule().fill(Theme.solid.opacity(i == index ? 1 : 0.18))
                        .frame(width: i == index ? 26 : 8, height: 8)
                }
            }.accessibilityElement().accessibilityLabel("Step \(index + 1) of \(steps.count)")
            HStack {
                if index > 0 {
                    Button { index -= 1 } label: {
                        Image(systemName: "arrow.left").frame(width: 52, height: 52)
                    }.accessibilityLabel("Previous step")
                }
                Button {
                    if index == steps.count - 1 { finish() } else { index += 1 }
                } label: {
                    Text(index == steps.count - 1 ? "Get started" : "Continue")
                        .font(.headline).padding().frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Theme.inverse).background(Theme.solid, in: Capsule())
                }
            }.padding(20)
        }
        .animation(reduced ? nil : .smooth(duration: 0.35), value: index)
        .foregroundStyle(Theme.solid).fontDesign(.rounded)
        .background(Theme.background.ignoresSafeArea())
    }
}
#endif
