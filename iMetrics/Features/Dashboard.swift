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
            model.switchTab(tab)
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
            let (layout, expanded) = proxy.pilotLayout(type: type, compactLandscape: compactLandscape)
            let wide = layout.wide
            let compact = layout.compactHeight && (asymmetric || compactLandscape)
            let slim = compactLandscape
            let duoLandscapeTopLeftCamera = slim && asymmetric && insets.leading > insets.trailing
            let margin: CGFloat = wide ? (slim ? 18 : 28) : 22

            ScrollView {
                VStack(alignment: .leading, spacing: slim ? 12 : wide ? 26 : compact ? 14 : 16) {
                    VStack(alignment: .leading, spacing: slim ? 8 : wide ? 20 : compact ? 10 : 12) {
                        if wide && slim && asymmetric {
                            BrandHeader(action: settings)
                                .padding(.leading, duoLandscapeTopLeftCamera ? max(insets.leading - margin, 0) : 0)
                                .padding(.top, duoLandscapeTopLeftCamera ? 4 : 0)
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

                    VStack(alignment: .leading, spacing: 14) {
                        if !slim {
                            ViewThatFits(in: .horizontal) {
                                HStack {
                                    Text("What you’ll check").font(.title3.bold()).fixedSize()
                                    Spacer()
                                    safetyButton.fixedSize()
                                }
                                VStack(alignment: .leading) {
                                    Text("What you’ll check").font(.title3.bold())
                                    safetyButton
                                }
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                InstrumentRow(title: "The phone and the seller", symbol: "person.text.rectangle",
                                              detail: "Compare the listing and check ownership.")
                                Divider()
                                InstrumentRow(title: "Screen, cameras and battery", symbol: "iphone",
                                              detail: "Try the hardware with guided checks.")
                                Divider()
                                InstrumentRow(title: "What still needs attention", symbol: "doc.text.magnifyingglass",
                                              detail: "Review concerns before you pay.")
                            }.panel()
                        }
                        layout.pair {
                            Button { model.selectPlan(.full) } label: {
                                InstrumentRow(title: "Full inspection", symbol: "magnifyingglass", detail: "20–30 min · More lenses and sensors", chevron: true)
                            }.buttonStyle(.plain).panel(12)
                            .accessibilityLabel("Full inspection")
                            .accessibilityValue("20 to 30 minutes of active checks")
                            if slim { safetyButton }
                        }
                        if let last = model.library.history.first {
                            Button { model.switchTab(.reports) } label: {
                                InstrumentRow(title: "Latest report", symbol: "doc.text", detail: last.session.title, chevron: true)
                            }.buttonStyle(.plain).panel()
                        }
                        Text("Times are estimates for active checks. Setup and handover take extra time.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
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

    private var safetyButton: some View {
        Button { safetyInfo = true } label: {
            Label("Safety guide", systemImage: "shield")
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }.buttonStyle(.plain)
    }

    private func heroText(slim: Bool) -> some View {
        let device = Registry.profile(for: PilotModel.device.model)?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unconfirmed model")
        return VStack(alignment: .leading, spacing: 12) {
            Text(device + " · iOS " + UIDevice.current.systemVersion + " · Development only")
                .font(.caption.weight(.medium)).foregroundStyle(Theme.muted)
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.hasSetupDraft ? "Pick up where you left off" : "Check before you buy")
                        .font(.system(slim ? .title2 : .largeTitle, design: .rounded, weight: .bold))
                        .tracking(-0.8).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(model.hasSetupDraft ? "Your setup is here while the app stays open." : "Find what to ask the seller and what to test on this iPhone.")
                        .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
                if !slim && !type.isAccessibilitySize {
                    Spacer(minLength: 0)
                    Sketch(subject: .full).frame(width: 104, height: 104).accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func newInspectionButton(wide: Bool, compact: Bool) -> some View {
        let title = model.hasSetupDraft ? "Continue setup" : "Start quick inspection"
        return Button {
            if model.hasSetupDraft { model.switchTab(.inspect) }
            else { model.selectPlan(.quick) }
        } label: {
            HStack(spacing: 8) {
                Text(title).font(.headline)
                Spacer()
                if !model.hasSetupDraft && !wide && !type.isAccessibilitySize {
                    Text("5–8 min").font(.subheadline.weight(.medium))
                }
                Image(systemName: "arrow.right")
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .frame(minHeight: compact ? 48 : 56)
            .foregroundStyle(Theme.inverse)
            .background(Theme.solid, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(model.hasSetupDraft ? "" : "5 to 8 minutes of active checks")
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
