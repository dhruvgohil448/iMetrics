#if DEBUG
import SwiftUI

private struct PilotCompactLandscapeKey: EnvironmentKey {
    static let defaultValue = false
}

private struct PilotAsymmetricInsetsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True on compact-height landscape screens (e.g., iPhone Duo outer landscape 678×466, standard iPhone landscape).
    var pilotCompactLandscape: Bool {
        get { self[PilotCompactLandscapeKey.self] }
        set { self[PilotCompactLandscapeKey.self] = newValue }
    }

    /// True when horizontal safe-area insets are asymmetric (iPhone Duo outer screen in portrait or landscape).
    var pilotAsymmetricInsets: Bool {
        get { self[PilotAsymmetricInsetsKey.self] }
        set { self[PilotAsymmetricInsetsKey.self] = newValue }
    }
}

/// Width and posture of the current window, including fold position and orientation.
struct PilotLayout {
    let wide: Bool
    let columns: Int
    let short: Bool
    /// Compact vertical height (e.g., iPhone Duo outer screen at 678 pt, iPhone SE at 667 pt).
    /// Standard modern iPhones (>= 812 pt) keep `false` so their layout stays unchanged.
    let compactHeight: Bool
    /// Compact landscape height (e.g., iPhone Duo outer landscape 678×466 or standard iPhone landscape).
    let compactLandscape: Bool
    /// Extra horizontal spacing placed at the center when a foldable division region is active.
    let divisionGap: CGFloat
    var margin: CGFloat { wide ? (compactLandscape ? 18 : 28) : 16 }
    var gap: CGFloat { wide ? max(compactLandscape ? 12 : 16, divisionGap) : 10 }
    var spacing: CGFloat { compactLandscape ? 10 : wide ? 20 : compactHeight ? 10 : 14 }

    init(width: CGFloat, height: CGFloat = .infinity, type: DynamicTypeSize,
         divisionGap: CGFloat = 0, compactLandscape: Bool = false) {
        self.divisionGap = divisionGap
        self.compactLandscape = compactLandscape
        short = height < 670 && width < 600 && type <= .large
        compactHeight = (height < 740 && width < 600 && !type.isAccessibilitySize) || compactLandscape
        wide = (width >= 600 || (compactLandscape && width >= 540)) && !type.isAccessibilitySize
        if type.isAccessibilitySize || width < 340 {
            columns = 1
        } else {
            columns = width >= 760 && type <= .xLarge ? 4 : 2
        }
    }

    // Keep every check in the accessibility tree, including rows below the fold.
    var checkPair: AnyLayout {
        columns >= 2 ? AnyLayout(HStackLayout(alignment: .top, spacing: gap))
                     : AnyLayout(VStackLayout(spacing: gap))
    }

    var checkRow: AnyLayout {
        columns == 4 ? AnyLayout(HStackLayout(alignment: .top, spacing: gap))
                     : AnyLayout(VStackLayout(spacing: gap))
    }

    var pair: AnyLayout {
        wide ? AnyLayout(HStackLayout(alignment: .top, spacing: gap))
             : AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
    }
}

extension GeometryProxy {
    /// True when the system places an asymmetric vertical status bar or corner camera safe area
    /// on one side (iPhone Duo outer screen in portrait or landscape).
    var hasAsymmetricHorizontalInsets: Bool {
        abs(safeAreaInsets.leading - safeAreaInsets.trailing) > 1
    }

    /// True whenever expanding content horizontally into the side safe area avoids a blank column
    /// without covering a symmetric compact-landscape Dynamic Island cutout.
    func expandsHorizontally(wide: Bool, compactLandscape: Bool) -> Bool {
        hasAsymmetricHorizontalInsets || (!compactLandscape && size.height > 420 && wide)
    }

    /// Returns a gap width to keep 2-column content clear of an active vertical hinge division (iOS 27.1+).
    func centerDivisionGap(fullWidth: CGFloat) -> CGFloat {
        guard #available(iOS 27.1, *), fullWidth > 0 else { return 0 }
        let midX = fullWidth / 2
        for region in reservedRegions(kind: .division) where region.isActive {
            let rect = region.frame
            if rect.height > rect.width && abs(rect.midX - midX) < fullWidth * 0.15 {
                return max(16, rect.width + 12)
            }
        }
        return 0
    }
}

struct PilotPage<Content: View>: View {
    let title: String
    let subtitle: String
    let settings: () -> Void
    @ViewBuilder let content: (PilotLayout) -> Content
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.pilotCompactLandscape) private var compactLandscape

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let asymmetric = proxy.hasAsymmetricHorizontalInsets
            let tentativeFullWidth = asymmetric || (!compactLandscape && proxy.size.height > 420)
                ? proxy.size.width + insets.leading + insets.trailing
                : proxy.size.width
            let baseLayout = PilotLayout(width: tentativeFullWidth, height: proxy.size.height,
                                         type: type, compactLandscape: compactLandscape)
            let expanded = proxy.expandsHorizontally(wide: baseLayout.wide, compactLandscape: compactLandscape)
            let fullWidth = expanded ? proxy.size.width + insets.leading + insets.trailing : proxy.size.width
            let layout = PilotLayout(width: fullWidth, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: fullWidth),
                                     compactLandscape: compactLandscape)
            // On the iPhone Duo outer portrait screen, the vertical status cluster occupies y ≈ 87..141 pt
            // inside the trailing safe area. Extending the peach header past it lets every row
            // below use the full width symmetrically with zero overlap or blank side strip.
            let duoOuterHeader = expanded && asymmetric && !compactLandscape && !layout.wide

            VStack(spacing: 0) {
                header(layout: layout, insets: insets, expanded: expanded, asymmetric: asymmetric,
                       duoOuterHeader: duoOuterHeader)
                content(layout)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: expanded ? .horizontal : [])
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.solid)
    }

    @ViewBuilder
    private func header(layout: PilotLayout, insets: EdgeInsets, expanded: Bool,
                        asymmetric: Bool, duoOuterHeader: Bool) -> some View {
        Group {
            if duoOuterHeader {
                VStack(alignment: .leading, spacing: 10) {
                    BrandHeader(title: "", subtitle: nil, action: settings)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .tracking(-1.0)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.leading, insets.leading)
                .padding(.trailing, insets.trailing)
                .padding(.top, 8)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, minHeight: 160, alignment: .bottomLeading)
            } else if layout.compactLandscape && asymmetric {
                // On iPhone Duo outer landscape:
                // - LandscapeLeft places the camera hole in the top-left corner (insets.leading > 0).
                // - LandscapeRight places the camera hole in the bottom-right corner (insets.trailing > 0),
                //   so the top header can span edge-to-edge symmetrically.
                let cameraTopLeft = insets.leading > insets.trailing
                BrandHeader(title: title, subtitle: subtitle, action: settings)
                    .padding(.leading, cameraTopLeft ? max(insets.leading, 18) : 18)
                    .padding(.trailing, 18)
                    .padding(.top, cameraTopLeft ? 8 : 4)
                    .padding(.bottom, cameraTopLeft ? 10 : 8)
                    .frame(maxWidth: .infinity, minHeight: cameraTopLeft ? 68 : nil, alignment: .center)
            } else {
                let slim = layout.compactLandscape
                BrandHeader(title: title, subtitle: subtitle, action: settings)
                    .padding(.horizontal, layout.wide ? (slim ? 18 : 28) : 22)
                    .padding(.leading, expanded ? insets.leading : 0)
                    .padding(.trailing, expanded ? insets.trailing : 0)
                    .padding(.top, slim ? 4 : layout.wide ? 16 : 6)
                    .padding(.bottom, slim ? 8 : layout.wide ? 22 : 12)
                    .frame(minHeight: expanded && !slim ? 106 : nil)
            }
        }
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: layout.compactLandscape ? 26 : 32,
                                   bottomTrailingRadius: layout.compactLandscape ? 26 : 32)
                .fill(Theme.peach)
                .ignoresSafeArea(.container, edges: [.top, .horizontal])
        }
    }
}

extension View {
    /// Attaches the floating Liquid Glass tab dock so scrolling content passes beneath it
    /// with a soft blurred edge instead of stopping above a dead bottom strip.
    /// Keeps the dock centered across the full width on iPhone Duo (where corner cameras sit far from
    /// center) and respects horizontal safe areas on symmetric compact-landscape iPhones.
    @ViewBuilder
    func floatingPilotDock<Dock: View>(fullWidth: Bool = true, compactLandscape: Bool = false,
                                       @ViewBuilder content: () -> Dock) -> some View {
        let edges: Edge.Set = fullWidth ? .horizontal : []
        if #available(iOS 26.0, *) {
            self
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom, alignment: .center, spacing: 0) {
                    content()
                        .padding(.top, compactLandscape ? 4 : 6)
                        .padding(.bottom, compactLandscape ? 2 : 4)
                        .frame(maxWidth: .infinity)
                        .ignoresSafeArea(.container, edges: edges)
                }
        } else {
            self.safeAreaInset(edge: .bottom, spacing: 0) {
                content()
                    .padding(.top, compactLandscape ? 4 : 6)
                    .padding(.bottom, compactLandscape ? 2 : 4)
                    .frame(maxWidth: .infinity)
                    .ignoresSafeArea(.container, edges: edges)
            }
        }
    }

    @ViewBuilder
    func pilotScrollEdgeSoftBottom() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            self
        }
    }

    func pilotSheetContent() -> some View {
        frame(maxWidth: 700, alignment: .leading)
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .fontDesign(.rounded)
    }

    func pilotListStyle() -> some View {
        listSectionSpacing(16)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .fontDesign(.rounded)
    }
}
#endif
