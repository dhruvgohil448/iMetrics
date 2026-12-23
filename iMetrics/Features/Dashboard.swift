#if DEBUG
import SwiftUI

struct PilotDock: View {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.accessibilityReduceMotion) private var reduced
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
        .padding(5)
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
                .font(.title3.weight(.medium))
                .foregroundStyle(selected ? Theme.inverse : Theme.solid)
                .frame(width: 64, height: 55)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 24)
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
    @State private var safetyInfo = false

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let asymmetric = proxy.hasAsymmetricHorizontalInsets
            let expanded = proxy.expandsHorizontally(wide: proxy.size.width >= 600 && !type.isAccessibilitySize)
            // The Duo status cluster occupies the header side area. Below it the full canvas is available.
            let fullWidth = expanded ? proxy.size.width + insets.leading + insets.trailing : proxy.size.width
            let layout = PilotLayout(width: fullWidth, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: fullWidth))
            let wide = layout.wide
            let compact = layout.compactHeight && asymmetric
            let margin: CGFloat = wide ? 28 : 22
            let gap: CGFloat = wide ? layout.gap : 8
            let columns = layout.columns

            ScrollView {
                VStack(alignment: .leading, spacing: wide ? 26 : compact ? 14 : 16) {
                    VStack(alignment: .leading, spacing: wide ? 20 : compact ? 10 : 12) {
                        // Top bar and hero stay clear of any vertical status cluster.
                        VStack(alignment: .leading, spacing: wide ? 20 : compact ? 10 : 12) {
                            BrandHeader(action: settings)
                            if wide {
                                HStack(spacing: layout.gap) {
                                    heroText
                                    newInspectionButton(wide: true, compact: false)
                                        .frame(maxWidth: 300)
                                }
                            } else {
                                heroText
                            }
                        }
                        .padding(.leading, expanded ? insets.leading : 0)
                        .padding(.trailing, expanded ? insets.trailing : 0)

                        // On the Duo outer screen this CTA sits below the status cluster (y ≈ 87..141 pt),
                        // so it spans the full width symmetrically with the cards below.
                        if !wide {
                            newInspectionButton(wide: false, compact: compact)
                        }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, wide ? 14 : 6)
                    .padding(.bottom, wide ? 28 : compact ? 14 : 16)
                    .background(Theme.peach, in: UnevenRoundedRectangle(bottomLeadingRadius: 38, bottomTrailingRadius: 38))

                    VStack(spacing: wide ? 20 : compact ? 10 : 14) {
                        HStack {
                            Text("Choose your plan").font(wide ? .title3.bold() : .headline)
                            Spacer()
                            Text("iOS " + UIDevice.current.systemVersion).font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        .padding(.horizontal, margin)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top), count: columns), spacing: gap) {
                            plan(.quick, .quick, Theme.lilac, compact: compact, wide: wide)
                            plan(.full, .full, Theme.yellow, compact: compact, wide: wide)
                            tile("Safety guide", "Before testing", .safe, Theme.mint, compact: compact, wide: wide) { safetyInfo = true }
                            tile("My reports", model.library.history.isEmpty ? "No saved reports" : "\(model.library.history.count) saved", .archive, Theme.peach, compact: compact, wide: wide) {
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

    private var heroText: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text((Registry.profile(for: PilotModel.device.model)?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unconfirmed model")) + " · Development only")
                .font(.subheadline).foregroundStyle(Theme.muted)
            (Text("Inspect this\n") + Text("iPhone").bold() + Text(" today."))
                .font(.system(.largeTitle, design: .rounded, weight: .regular))
                .tracking(-1.2)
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
            .padding(.horizontal, 22)
            .frame(minHeight: wide ? 60 : compact ? 52 : 56)
            .background(Theme.solid.opacity(0.075), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New inspection")
    }

    private func plan(_ scope: Scope, _ art: Sketch.Subject, _ color: Color, compact: Bool, wide: Bool) -> some View {
        let detail = scope == .quick ? "Core checks & guidance" : "Adds rotation & more guides"
        return tile(scope == .quick ? "Quick inspection" : "Full inspection", detail, art, color, compact: compact, wide: wide) {
            model.scope = scope
            model.newInspection()
        }
    }

    private func tile(_ title: String, _ detail: String, _ subject: Sketch.Subject, _ color: Color,
                      compact: Bool, wide: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(wide ? .title3.bold() : .headline).tracking(-0.4).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(wide ? .subheadline : .caption).foregroundStyle(Theme.solid.opacity(0.8))
                    .frame(minHeight: type > .large ? nil : compact ? 24 : 30, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                if wide { Spacer(minLength: 10) }
                HStack(alignment: .bottom, spacing: 0) {
                    Sketch(subject: subject)
                        .frame(maxWidth: wide ? 116 : compact ? 80 : 94)
                        .frame(height: wide ? 116 : compact ? 80 : 94)
                        .offset(x: -6, y: 1)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.body.weight(.medium))
                        .frame(width: wide ? 40 : 36, height: wide ? 40 : 36)
                        .background(Theme.solid.opacity(0.10), in: Circle())
                        .padding(.bottom, compact ? 10 : 14)
                }
            }
            .padding(.top, wide ? 22 : compact ? 14 : 18).padding(.horizontal, wide ? 20 : 16)
            .frame(maxWidth: .infinity, minHeight: wide ? 236 : nil, alignment: .topLeading)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 28 : 34))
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
