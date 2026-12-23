#if DEBUG
import SwiftUI

struct PilotDock: View {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.pilotCompactLandscape) private var compactLandscape
    @Namespace private var selection
    @ObservedObject var model: PilotModel

    var body: some View {
        Group {
            if #available(iOS 26.0, *), !opaque {
                GlassEffectContainer(spacing: 0) {
                    dockRow
                        .glassEffect(.regular.interactive(), in: Capsule())
                }
            } else {
                dockRow
                    .background(opaque ? AnyShapeStyle(Theme.surface) : AnyShapeStyle(.thinMaterial), in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.solid.opacity(0.09)))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            }
        }
        .animation(reduced ? nil : .spring(duration: 0.35, bounce: 0.18), value: model.tab)
        .disabled(model.busy || model.error != nil)
    }

    private var dockRow: some View {
        HStack(spacing: 2) {
            item(.home, "Home", "house")
            item(.inspect, "Inspect", "square.grid.2x2")
            item(.reports, "Reports", "doc.text")
        }
        .padding(compactLandscape ? 4 : 5)
    }

    private func item(_ tab: PilotModel.Tab, _ name: String, _ icon: String) -> some View {
        let selected = model.tab == tab
        return Button {
            guard !selected else { return }
            if tab == .inspect && model.session == nil {
                model.newInspection()
            } else {
                model.page = tab == .inspect ? .overview : .home
                model.tab = tab
            }
        } label: {
            Image(systemName: icon)
                .font((compactLandscape ? Font.body : Font.title3).weight(.medium))
                .foregroundStyle(selected ? Theme.inverse : Theme.solid)
                .frame(width: compactLandscape ? 58 : 64, height: compactLandscape ? 46 : 55)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: compactLandscape ? 21 : 24)
                            .fill(Theme.solid)
                            .matchedGeometryEffect(id: "pilot-dock-selection", in: selection)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct Dashboard: View {
    @ObservedObject var model: PilotModel
    let settings: () -> Void
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.pilotCompactLandscape) private var compactLandscape
    @State private var safetyInfo = false

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let asymmetric = proxy.hasAsymmetricHorizontalInsets
            let tentativeWidth = asymmetric || (!compactLandscape && proxy.size.height > 420)
                ? proxy.size.width + insets.leading + insets.trailing
                : proxy.size.width
            let baseWide = (tentativeWidth >= 600 || (compactLandscape && tentativeWidth >= 540)) && !type.isAccessibilitySize
            let expanded = proxy.expandsHorizontally(wide: baseWide, compactLandscape: compactLandscape)
            // The Duo status cluster or corner camera occupies one side corner; below it the full canvas is available.
            let fullWidth = expanded ? proxy.size.width + insets.leading + insets.trailing : proxy.size.width
            let layout = PilotLayout(width: fullWidth, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: fullWidth),
                                     compactLandscape: compactLandscape)
            let wide = layout.wide
            let compact = layout.compactHeight && (asymmetric || compactLandscape)
            let slim = compactLandscape
            let duoLandscapeTopLeftCamera = slim && asymmetric && insets.leading > insets.trailing
            let margin: CGFloat = wide ? (slim ? 18 : 28) : 22
            let gap: CGFloat = wide ? layout.gap : 8
            let columns = layout.columns

            ScrollView {
                VStack(alignment: .leading, spacing: slim ? 12 : wide ? 26 : compact ? 14 : 16) {
                    VStack(alignment: .leading, spacing: slim ? 8 : wide ? 20 : compact ? 10 : 12) {
                        if duoLandscapeTopLeftCamera {
                            // Keep only BrandHeader clear of the top-left camera dot; hero & CTA use full width below.
                            BrandHeader(action: settings)
                                .padding(.leading, max(insets.leading - margin, 0))
                                .padding(.top, 4)
                            HStack(spacing: layout.gap) {
                                heroText(slim: true)
                                newInspectionButton(wide: true, compact: true)
                                    .frame(maxWidth: 230)
                            }
                        } else if slim && asymmetric {
                            // LandscapeRight places the camera at the bottom-right; full top header is unobstructed.
                            BrandHeader(action: settings)
                            HStack(spacing: layout.gap) {
                                heroText(slim: true)
                                newInspectionButton(wide: true, compact: true)
                                    .frame(maxWidth: 230)
                            }
                        } else {
                            // Top bar and hero stay clear of any vertical status cluster.
                            VStack(alignment: .leading, spacing: slim ? 8 : wide ? 20 : compact ? 10 : 12) {
                                BrandHeader(action: settings)
                                if wide {
                                    HStack(spacing: layout.gap) {
                                        heroText(slim: slim)
                                        newInspectionButton(wide: true, compact: slim)
                                            .frame(maxWidth: slim ? 230 : 300)
                                    }
                                } else {
                                    heroText(slim: false)
                                }
                            }
                            .padding(.leading, expanded ? insets.leading : 0)
                            .padding(.trailing, expanded ? insets.trailing : 0)
                        }

                        // On the Duo outer portrait screen this CTA sits below the status cluster (y ≈ 87..141 pt),
                        // so it spans the full width symmetrically with the cards below.
                        if !wide {
                            newInspectionButton(wide: false, compact: compact)
                        }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, slim ? 4 : wide ? 14 : 6)
                    .padding(.bottom, slim ? 10 : wide ? 28 : compact ? 14 : 16)
                    .background(Theme.peach, in: UnevenRoundedRectangle(bottomLeadingRadius: slim ? 26 : 38, bottomTrailingRadius: slim ? 26 : 38))

                    VStack(spacing: slim ? 10 : wide ? 20 : compact ? 10 : 14) {
                        HStack {
                            Text("Choose your plan").font(slim ? .headline : wide ? .title3.bold() : .headline)
                            Spacer()
                            Text("iOS " + UIDevice.current.systemVersion).font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, margin)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top), count: columns), spacing: gap) {
                            plan(.quick, .quick, Theme.lilac, compact: compact, wide: wide, slim: slim)
                            plan(.full, .full, Theme.yellow, compact: compact, wide: wide, slim: slim)
                            tile("Safety guide", "Before testing", .safe, Theme.mint, compact: compact, wide: wide, slim: slim) { safetyInfo = true }
                            tile("My reports", model.library.history.isEmpty ? "No saved reports" : "\(model.library.history.count) saved", .archive, Theme.peach, compact: compact, wide: wide, slim: slim) {
                                model.tab = .reports
                            }
                        }
                        .padding(.horizontal, wide ? margin : 8)
                    }
                    Label("Sensor checks require a physical iPhone.", systemImage: "info.circle")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .padding(.horizontal, margin)
                }
                .padding(.bottom, 20)
            }
            .pilotScrollEdgeSoftBottom()
            .background(alignment: .top) {
                Theme.peach.frame(height: 100).ignoresSafeArea(edges: .top)
            }
            .ignoresSafeArea(.container, edges: expanded ? .horizontal : [])
        }
        .foregroundStyle(Theme.solid)
        .sheet(isPresented: $safetyInfo) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 18) {
                        InstrumentHero(art: .stop, eyebrow: "Safety guide", title: "Check first",
                                       detail: "Stop testing and charging if the phone is hot, swollen, lifting or visibly damaged.")
                        InstrumentRow(title: "Get permission", symbol: "hand.raised", detail: "Ask before removing a case. Never pry open the phone.")
                        InstrumentRow(title: "Keep credentials private", symbol: "lock", detail: "Only the owner should enter their credentials.")
                    }.pilotSheetContent()
                }
                .toolbar { Button("Done") { safetyInfo = false } }
            }.presentationDetents([.medium, .large])
        }
    }

    private func heroText(slim: Bool) -> some View {
        VStack(alignment: .leading, spacing: slim ? 2 : 6) {
            Text((Registry.profile(for: PilotModel.device.model)?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unconfirmed model")) + " · Development only")
                .font(slim ? .caption : .subheadline).foregroundStyle(Theme.muted)
            let headline = slim
                ? Text("Inspect this ") + Text("iPhone").bold() + Text(" today.")
                : Text("Inspect this\n") + Text("iPhone").bold() + Text(" today.")
            headline
                .font(.system(slim ? .title2 : .largeTitle, design: .rounded, weight: .regular))
                .tracking(slim ? -0.6 : -1.2)
                .accessibilityLabel("Inspect this iPhone")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func newInspectionButton(wide: Bool, compact: Bool) -> some View {
        Button(action: model.newInspection) {
            HStack {
                Text("New inspection").font(.body.weight(.medium))
                Spacer()
                Image(systemName: "arrow.up.right").font(.title3)
            }
            .padding(.horizontal, compact ? 18 : 22)
            .frame(minHeight: compact ? 48 : wide ? 60 : 56)
            .background(Theme.solid.opacity(0.075), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New inspection")
    }

    private func plan(_ scope: Scope, _ art: Sketch.Subject, _ color: Color, compact: Bool, wide: Bool, slim: Bool) -> some View {
        let detail = scope == .quick ? "Core checks & guidance" : "Adds rotation & more guides"
        return tile(scope == .quick ? "Quick inspection" : "Full inspection", detail, art, color, compact: compact, wide: wide, slim: slim) {
            model.scope = scope
            model.newInspection()
        }
    }

    private func tile(_ title: String, _ detail: String, _ subject: Sketch.Subject, _ color: Color,
                      compact: Bool, wide: Bool, slim: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(alignment: .leading, spacing: slim ? 2 : 4) {
                Text(title).font(slim ? .subheadline.bold() : wide ? .title3.bold() : .headline).tracking(-0.4).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(slim ? .caption : wide ? .subheadline : .caption).foregroundStyle(Theme.solid.opacity(0.8))
                    .frame(minHeight: type > .large ? nil : (slim ? 18 : compact ? 24 : 30), alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                if wide && !slim { Spacer(minLength: 10) }
                HStack(alignment: .bottom, spacing: 0) {
                    Sketch(subject: subject)
                        .frame(maxWidth: slim ? 60 : wide ? 116 : compact ? 80 : 94)
                        .frame(height: slim ? 60 : wide ? 116 : compact ? 80 : 94)
                        .offset(x: -4, y: 1)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font((slim ? Font.caption : Font.body).weight(.medium))
                        .frame(width: slim ? 30 : wide ? 40 : 36, height: slim ? 30 : wide ? 40 : 36)
                        .background(Theme.solid.opacity(0.10), in: Circle())
                        .padding(.bottom, slim ? 6 : compact ? 10 : 14)
                }
            }
            .padding(.top, slim ? 12 : wide ? 22 : compact ? 14 : 18).padding(.horizontal, slim ? 14 : wide ? 20 : 16)
            .frame(maxWidth: .infinity, minHeight: slim ? 108 : wide ? 236 : nil, alignment: .topLeading)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: slim ? 24 : compact ? 28 : 34))
        }.buttonStyle(.plain).multilineTextAlignment(.leading)
    }
}

struct BrandHeader: View {
    var title = "iMetrics"
    var subtitle: String?
    @State private var profile = false
    let action: () -> Void
    var body: some View {
        HStack {
            HStack(spacing: 3) {
                ForEach([12, 22, 16, 9], id: \.self) { height in
                    Capsule().frame(width: 5, height: CGFloat(height))
                }
            }
            .rotationEffect(.degrees(18))
            .accessibilityHidden(true)
            if !title.isEmpty {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(subtitle == nil ? .headline : .title2.bold()).tracking(-0.5).accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            Spacer()
            Button { profile = true } label: {
                Image(systemName: "iphone")
                    .font(.title3).frame(width: 44, height: 44)
                    .background(Theme.solid.opacity(0.065), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Device profile")
                .sheet(isPresented: $profile) { DeviceProfileView() }
            Button(action: action) {
                Image(systemName: "slider.horizontal.3").font(.title3)
                    .frame(width: 44, height: 44)
                    .background(Theme.solid.opacity(0.065), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Settings")
        }
    }
}
#endif
