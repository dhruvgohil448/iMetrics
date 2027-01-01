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
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 19, weight: .medium))
                Text(name).font(.caption2.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
                .foregroundStyle(selected ? Theme.inverse : Theme.solid)
                .frame(width: compactLandscape ? 76 : 88, height: compactLandscape ? 46 : 55)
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
            let (layout, expanded) = proxy.pilotLayout(type: type, compactLandscape: compactLandscape)
            let margin: CGFloat = compactLandscape ? 16 : 20

            ScrollView {
                VStack(alignment: .leading, spacing: compactLandscape ? 8 : 16) {
                    BrandHeader(action: settings)
                    heroText(slim: compactLandscape, expandedArt: proxy.size.height >= 655 && proxy.size.width >= 355 && !layout.wide && type <= .large)
                        .padding(18)
                        .background(LinearGradient(colors: [Theme.lilac, Theme.mint],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 30))

                    VStack(alignment: .leading, spacing: 10) {
                        layout.pair {
                            planButton(model.hasSetupDraft ? model.scope : .quick, primary: true)
                            planButton(model.hasSetupDraft && model.scope == .full ? .quick : .full, primary: false)
                        }
                        safetyButton.frame(maxWidth: .infinity)
                        if let last = model.library.history.first {
                            Button { model.switchTab(.reports) } label: {
                                InstrumentRow(title: "Latest report", symbol: "doc.text", detail: last.session.title, chevron: true)
                            }.buttonStyle(.plain).panel()
                        }
                    }
                }
                .padding(.horizontal, margin)
                .padding(.vertical, 8)
                .padding(.leading, expanded ? insets.leading : 0)
                .padding(.trailing, expanded ? insets.trailing : 0)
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

    private func heroText(slim: Bool, expandedArt: Bool) -> some View {
        let device = Registry.profile(for: PilotModel.device.model)?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unconfirmed model")
        return VStack(alignment: .leading, spacing: 12) {
            Text(device + " · Development only")
                .font(.caption.weight(.medium)).foregroundStyle(Theme.muted)
            if expandedArt {
                InspectionArtwork(expanded: true).frame(maxWidth: .infinity)
            }
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.hasSetupDraft ? "Resume setup" : "Check this iPhone")
                        .font(.system(slim ? .title2 : expandedArt ? .title : .largeTitle, design: .rounded, weight: .bold))
                        .tracking(-0.8).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if model.hasSetupDraft {
                        Text(model.scope == .full ? "Full inspection" : "Quick inspection").font(.subheadline)
                    }
                }
                if !expandedArt && !slim && !type.isAccessibilitySize {
                    Spacer(minLength: 0)
                    InspectionArtwork()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func planButton(_ scope: Scope, primary: Bool) -> some View {
        let resume = primary && model.hasSetupDraft
        let quick = scope == .quick
        let title = resume ? "Continue setup" : quick ? "Quick inspection" : "Full inspection"
        let detail = quick ? "Screen, cameras and battery" : "Quick checks plus lenses and sensors"
        let time = quick ? "5–8 min" : "20–30 min"
        return InspectionChoice(title: title, detail: resume ? "Setup lasts until you close the app." : detail,
                                badge: time, primary: primary, compact: compactLandscape) {
            if resume { model.switchTab(.inspect) }
            else { model.selectPlan(scope) }
        }
        .accessibilityLabel(quick && !resume ? "Start quick inspection" : title)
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
