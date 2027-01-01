import SwiftUI

/// Decorative front/back preview. It never reads or represents the inspected model.
struct InspectionArtwork: View {
    @CheckReduceMotion private var reduced
    @State private var back = false
    var expanded = false
    @GestureState private var drag: CGFloat = 0

    private var tilt: Double {
        reduced ? 0 : Double(max(-1, min(1, drag / 110)))
    }

    var body: some View {
        ZStack {
            if expanded {
                ForEach(0..<3, id: \.self) { ring in
                    Ellipse()
                        .stroke(.white.opacity(0.65 - Double(ring) * 0.13), lineWidth: 1.2)
                        .frame(width: 212 + CGFloat(ring) * 28, height: 118 + CGFloat(ring) * 25)
                        .rotationEffect(.degrees((back ? 24 : -24) + tilt * 14))
                }
            } else {
                Circle().fill(.white.opacity(0.22)).frame(width: 104, height: 104)
                Circle().stroke(.white.opacity(0.5), lineWidth: 1).frame(width: 94, height: 94)
            }
            PhoneFace(turn: back ? 1 : 0)
                .scaleEffect(expanded ? 2 : 1)
                .rotation3DEffect(.degrees(tilt * 44), axis: (x: 0, y: 1, z: 0))
                .rotationEffect(.degrees((back ? -12 : 11) + 6 * tilt))
                .shadow(color: .black.opacity(0.21), radius: expanded ? 16 : 7, x: 2, y: expanded ? 14 : 6)
                .animation(reduced ? nil : .spring(duration: 0.28), value: drag == 0)
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 15, weight: .semibold))
                .rotationEffect(.degrees(back && !reduced ? 180 : 0))
                .frame(width: expanded ? 46 : 36, height: expanded ? 46 : 36)
                .inspectionGlass(in: Circle())
                .offset(x: expanded ? 77 : 31, y: expanded ? 57 : 33)
        }
        .frame(width: expanded ? 248 : 108, height: expanded ? 226 : 112)
        .contentShape(Rectangle())
        .animation(reduced ? nil : .spring(duration: 0.45, bounce: 0.18), value: back)
        .onTapGesture { back.toggle() }
        .simultaneousGesture(DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                if abs(value.translation.width) > abs(value.translation.height) {
                    state = value.translation.width
                }
            }
            .onEnded { value in
                if abs(value.translation.width) > max(36, abs(value.translation.height)) {
                    back.toggle()
                }
            })
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { back.toggle() }
        .accessibilityLabel("Turn phone illustration over")
        .accessibilityValue(back ? "Back" : "Front")
    }
}

private struct PhoneFace: View, Animatable {
    var turn: Double
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    private var back: Bool { turn >= 0.5 }
    private let graphite = Color(red: 0.11, green: 0.12, blue: 0.18)

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 13).fill(graphite)
            if back {
                RoundedRectangle(cornerRadius: 11).fill(.linearGradient(
                    colors: [.white, Color(red: 0.65, green: 0.72, blue: 0.99)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)).padding(2)
                VStack(spacing: 2) {
                    ForEach(0..<2, id: \.self) { _ in
                        Circle().fill(graphite).frame(width: 12, height: 12)
                            .overlay(Circle().stroke(.white.opacity(0.6)).padding(3))
                    }
                }.offset(x: -12, y: 8)
            } else {
                ZStack {
                    LinearGradient(colors: [Color(red: 0.34, green: 0.36, blue: 0.92),
                                            Color(red: 0.93, green: 0.76, blue: 1)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle().fill(.white.opacity(0.4)).frame(width: 62).offset(x: 14, y: -18)
                    Circle().fill(.mint.opacity(0.65)).frame(width: 70).offset(x: -6, y: 35)
                    Circle().stroke(.white.opacity(0.8), lineWidth: 1).frame(width: 55).offset(y: 25)
                }.frame(width: 46, height: 88).clipShape(RoundedRectangle(cornerRadius: 10)).padding(3)
                Capsule().fill(graphite).frame(width: 17, height: 5).padding(.top, 6)
            }
        }
        .frame(width: 52, height: 94)
        // Change sides when the illustration is edge-on, keeping camera placement readable.
        .rotation3DEffect(.degrees(180 * (turn - (back ? 1 : 0))), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}

private struct InspectionGlass<S: Shape>: ViewModifier {
    let shape: S
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @CheckReduceMotion private var reduced

    @ViewBuilder func body(content: Content) -> some View {
        if opaque || contrast == .increased {
            content.background(Theme.surface, in: shape)
                .overlay(shape.stroke(Theme.solid.opacity(0.35), lineWidth: 1))
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.interactive(interactive && !reduced), in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.55), lineWidth: 1))
        }
    }
}

extension View {
    func inspectionGlass<S: Shape>(in shape: S, interactive: Bool = true) -> some View {
        modifier(InspectionGlass(shape: shape, interactive: interactive))
    }
}

struct InspectionChoice: View {
    let title: String
    let detail: String
    let badge: String
    let primary: Bool
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Text(title).font(.headline).fixedSize()
                            Spacer()
                            Text(badge).font(.subheadline).fixedSize()
                        }
                        VStack(alignment: .leading) {
                            Text(title).font(.headline)
                            Text(badge).font(.subheadline)
                        }
                    }
                    Text(detail)
                        .font(.footnote).opacity(0.85)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.right")
            }
            .padding(.horizontal, 18).padding(.vertical, compact ? 10 : 16)
            .foregroundStyle(primary ? Theme.inverse : Theme.solid)
            .background(primary ? Theme.solid : Theme.surface, in: RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(CheckPressStyle())
        .accessibilityLabel(title)
        .accessibilityValue(badge + ". " + detail)
    }
}

struct InspectionLaunchCard: View {
    let begin: (Bool) -> Void
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.verticalSizeClass) private var vertical
    @CheckReduceMotion private var reduced
    @State private var preview = false

    private var compact: Bool { vertical == .compact || type.isAccessibilitySize }

    var body: some View {
        VStack(spacing: 12) {
            introduction
            InspectionChoice(title: "Before purchase", detail: "Review ownership and condition",
                             badge: "\(BuyerChecklist.before.count) checks", primary: true) { begin(false) }
            InspectionChoice(title: "After reset", detail: "Confirm activation and handover",
                             badge: "\(Handover.after.count) checks", primary: false) { begin(true) }
        }
    }

    private var introduction: some View {
        VStack(spacing: 10) {
            if preview {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Before purchase").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(Array(BuyerChecklist.before.enumerated()), id: \.element.id) { index, step in
                        Text("\(index + 1).  \(step.title)").font(.subheadline)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24))
                .transition(reduced ? .identity : .opacity.combined(with: .scale(scale: 0.94, anchor: .top)))
            } else {
                if !compact {
                    InspectionArtwork(expanded: true)
                        .accessibilityIdentifier("checklist.phone")
                }
                Text("Check this iPhone")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .tracking(-0.9).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Manual checks · No sign-in").font(.subheadline)
            }
            previewButton
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(Theme.solid)
        .padding(18)
        .background {
            ZStack {
                LinearGradient(colors: [Theme.lilac, Theme.mint, Theme.peach],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(.purple.opacity(0.25)).blur(radius: 42)
                    .frame(width: 220, height: 220).offset(x: -105, y: -105)
                Circle().fill(.cyan.opacity(0.32)).blur(radius: 36)
                    .frame(width: 200, height: 200).offset(x: 125, y: -32)
            }.clipShape(RoundedRectangle(cornerRadius: 36))
        }
    }

    private var previewButton: some View {
        Button {
            withAnimation(reduced ? nil : .spring(duration: 0.35, bounce: 0.12)) { preview.toggle() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus").rotationEffect(.degrees(preview ? 45 : 0))
                Text(preview ? "Close preview" : "Preview purchase checks").font(.subheadline.weight(.semibold))
            }.padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: 50)
                .inspectionGlass(in: Capsule())
        }
        .buttonStyle(CheckPressStyle())
        .accessibilityLabel("Preview purchase checks")
        .accessibilityValue(preview ? "Expanded" : "Collapsed")
    }
}
