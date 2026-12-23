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
    @Environment(\.dynamicTypeSize) private var type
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
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let asymmetric = proxy.hasAsymmetricHorizontalInsets
            let compactLandscape = proxy.size.height > 0 && proxy.size.height < 520 && proxy.size.width > proxy.size.height
            let tentativeWidth = asymmetric || (!compactLandscape && proxy.size.height > 420)
                ? proxy.size.width + insets.leading + insets.trailing
                : proxy.size.width
            let baseWide = (tentativeWidth >= 600 || (compactLandscape && tentativeWidth >= 540)) && !type.isAccessibilitySize
            let expanded = proxy.expandsHorizontally(wide: baseWide, compactLandscape: compactLandscape)
            let fullWidth = expanded ? proxy.size.width + insets.leading + insets.trailing : proxy.size.width
            let layout = PilotLayout(width: fullWidth, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: fullWidth),
                                     compactLandscape: compactLandscape)
            let duoOuter = expanded && asymmetric && !compactLandscape && !layout.wide
            let cameraTopLeft = compactLandscape && asymmetric && insets.leading > insets.trailing

            VStack(spacing: 0) {
                HStack {
                    Label("iMetrics", systemImage: "waveform").font(.headline)
                    Spacer()
                    Button("Skip tour", action: finish).frame(minHeight: 44)
                }
                .padding(.leading, cameraTopLeft ? max(insets.leading, 18) : (expanded ? 22 + insets.leading : 22))
                .padding(.trailing, compactLandscape && asymmetric ? 18 : (expanded ? 22 + insets.trailing : 22))
                .frame(minHeight: duoOuter ? 160 : cameraTopLeft ? 68 : nil, alignment: duoOuter ? .top : .center)
                .padding(.top, duoOuter ? 12 : 0)
                ScrollView {
                    ViewThatFits(in: .horizontal) {
                        if !type.isAccessibilitySize {
                            HStack(spacing: max(28, layout.divisionGap)) {
                                illustration(step, height: layout.wide ? 300 : 250).frame(width: 280)
                                description(step).frame(minWidth: 310)
                            }
                        }
                        VStack(alignment: .leading, spacing: 20) {
                            illustration(step, height: layout.compactHeight ? 210 : 250)
                            description(step)
                        }
                    }
                    .padding(layout.margin)
                    .id(index)
                    .transition(reduced ? .identity : .opacity.combined(with: .offset(y: 12)))
                }
                .pilotScrollEdgeSoftBottom()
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
            .frame(maxWidth: 960, maxHeight: .infinity)
            .frame(maxWidth: .infinity)
            .ignoresSafeArea(.container, edges: expanded ? .horizontal : [])
        }
        .animation(reduced ? nil : .smooth(duration: 0.35), value: index)
        .foregroundStyle(Theme.solid).fontDesign(.rounded)
        .background(Theme.background.ignoresSafeArea())
    }
    private func illustration(_ step: Step, height: CGFloat = 250) -> some View {
        ZStack {
            Circle().fill(Theme.surface.opacity(0.45)).padding(25)
            Sketch(subject: step.art).frame(width: height * 0.74, height: height * 0.74)
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .background(step.color, in: RoundedRectangle(cornerRadius: 36))
        .accessibilityHidden(true)
    }

    private func description(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(step.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text(step.copy).font(.title3).foregroundStyle(Theme.muted).lineSpacing(3)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
