import SwiftUI

@propertyWrapper
struct CheckReduceMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var systemPreference

    var wrappedValue: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["IMETRICS_REDUCE_MOTION"] == "1" { return true }
        #endif
        return systemPreference
    }
}

struct CheckPressStyle: ButtonStyle {
    @CheckReduceMotion private var reduced

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.76 : 1)
            .scaleEffect(configuration.isPressed && !reduced ? 0.975 : 1)
            .animation(reduced ? nil : .spring(duration: 0.2, bounce: 0.16), value: configuration.isPressed)
    }
}

struct ChecklistTrail: View {
    let checklist: BuyerChecklist
    let current: Int
    let select: (Int) -> Void
    @Namespace private var cursor
    @CheckReduceMotion private var reduced

    var body: some View {
        let steps = checklist.steps
        VStack(alignment: .leading, spacing: 4) {
            Text("\(checklist.answers.count) of \(steps.count) answered")
                .font(.subheadline.weight(.semibold)).monospacedDigit()
                .contentTransition(reduced ? .identity : .numericText())
            ViewThatFits(in: .horizontal) {
                strip
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) { strip }
                        .onChange(of: current, initial: true) { _, index in
                            proxy.scrollTo(index, anchor: .center)
                        }
                }
            }
        }
        .animation(reduced ? nil : .spring(duration: 0.32, bounce: 0.1), value: current)
    }

    @Environment(\.accessibilityReduceTransparency) private var opaque

    @ViewBuilder private var strip: some View {
        if #available(iOS 26, *), !opaque && !reduced {
            GlassEffectContainer(spacing: 0) { stepButtons }
        } else {
            stepButtons
        }
    }

    @ViewBuilder private func marker(_ label: some View, active: Bool) -> some View {
        if active {
            if #available(iOS 26, *), !opaque && !reduced {
                label.frame(width: 40, height: 40)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .glassEffectID("step", in: cursor)
                    .overlay(Circle().stroke(Theme.solid, lineWidth: 2))
            } else {
                label.overlay(Circle().stroke(Theme.solid, lineWidth: 2)
                    .frame(width: 39, height: 39)
                    .matchedGeometryEffect(id: "active", in: cursor))
            }
        } else {
            label
        }
    }

    private var stepButtons: some View {
        HStack(spacing: 0) {
            ForEach(checklist.steps.indices, id: \.self) { index in
                let step = checklist.steps[index]
                let answer = checklist.answers[step.id]
                Button { select(index) } label: {
                    marker(ZStack {
                        Circle().fill(fill(answer)).frame(width: 32, height: 32)
                        Group {
                            switch answer {
                            case .observed: Image(systemName: "eye.fill")
                            case .concern: Image(systemName: "exclamationmark.triangle.fill")
                            case .skipped: Image(systemName: "forward.end.fill")
                            case nil: Text(String(index + 1))
                            }
                        }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .transition(reduced ? .identity : .scale(scale: 0.65).combined(with: .opacity))
                    }.foregroundStyle(Theme.solid), active: current == index)
                    .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(CheckPressStyle())
                .accessibilityLabel("Step \(index + 1), " + step.title)
                .accessibilityValue(answer?.rawValue ?? "Unanswered")
                .accessibilityAddTraits(index == current ? .isSelected : [])
                .id(index)
            }
        }
    }

    private func fill(_ answer: BuyerChecklist.Answer?) -> Color {
        switch answer {
        case .observed: Theme.mint
        case .concern: Theme.coral
        case .skipped: Theme.yellow
        case nil: Theme.surface
        }
    }
}
