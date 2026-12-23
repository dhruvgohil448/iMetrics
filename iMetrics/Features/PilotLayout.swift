#if DEBUG
import SwiftUI

/// Width of the current window, including changes in fold position and orientation.
struct PilotLayout {
    let wide: Bool
    let columns: Int
    let short: Bool
    /// Compact vertical height (e.g., iPhone Duo outer screen at 678 pt, iPhone SE at 667 pt).
    /// Standard modern iPhones (>= 812 pt) keep `false` so their layout stays unchanged.
    let compactHeight: Bool
    /// Extra horizontal spacing placed at the center when a foldable division region is active.
    let divisionGap: CGFloat
    var margin: CGFloat { wide ? 28 : 16 }
    var gap: CGFloat { wide ? max(16, divisionGap) : 10 }
    var spacing: CGFloat { wide ? 20 : compactHeight ? 10 : 14 }

    init(width: CGFloat, height: CGFloat = .infinity, type: DynamicTypeSize, divisionGap: CGFloat = 0) {
        self.divisionGap = divisionGap
        short = height < 670 && width < 600 && type <= .large
        compactHeight = height < 740 && width < 600 && !type.isAccessibilitySize
        wide = width >= 600 && !type.isAccessibilitySize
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
    /// True when the system places an asymmetric vertical status bar / rail on one side (iPhone Duo outer screen).
    var hasAsymmetricHorizontalInsets: Bool {
        abs(safeAreaInsets.leading - safeAreaInsets.trailing) > 1
    }

    /// True whenever expanding content horizontally into the side safe area avoids a blank column
    /// without covering a compact-landscape camera cutout.
    func expandsHorizontally(wide: Bool) -> Bool {
        size.height > 420 && (wide || hasAsymmetricHorizontalInsets)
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

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let asymmetric = proxy.hasAsymmetricHorizontalInsets
            let tentativeFullWidth = proxy.size.height > 420 && asymmetric
                ? proxy.size.width + insets.leading + insets.trailing
                : proxy.size.width
            let baseLayout = PilotLayout(width: tentativeFullWidth, height: proxy.size.height, type: type)
            let expanded = proxy.expandsHorizontally(wide: baseLayout.wide)
            let fullWidth = expanded ? proxy.size.width + insets.leading + insets.trailing : proxy.size.width
            let layout = PilotLayout(width: fullWidth, height: proxy.size.height, type: type,
                                     divisionGap: proxy.centerDivisionGap(fullWidth: fullWidth))
            // On the iPhone Duo outer screen, the vertical status cluster occupies y ≈ 87..141 pt
            // inside the trailing safe area. Extending the peach header past it lets every row
            // below use the full width symmetrically with zero overlap or blank side strip.
            let duoOuterHeader = expanded && asymmetric && !layout.wide

            VStack(spacing: 0) {
                header(layout: layout, insets: insets, expanded: expanded, duoOuterHeader: duoOuterHeader)
                content(layout)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(.container, edges: expanded ? .horizontal : [])
        }
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.solid)
    }

    @ViewBuilder
    private func header(layout: PilotLayout, insets: EdgeInsets, expanded: Bool, duoOuterHeader: Bool) -> some View {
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
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, minHeight: 148, alignment: .bottomLeading)
            } else {
                BrandHeader(title: title, subtitle: subtitle, action: settings)
                    .padding(.horizontal, layout.wide ? 28 : 22)
                    .padding(.leading, expanded ? insets.leading : 0)
                    .padding(.trailing, expanded ? insets.trailing : 0)
                    .padding(.top, layout.wide ? 16 : 6)
                    .padding(.bottom, layout.wide ? 22 : 12)
                    .frame(minHeight: expanded ? 106 : nil)
            }
        }
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32)
                .fill(Theme.peach)
                .ignoresSafeArea(.container, edges: [.top, .horizontal])
        }
    }
}

extension View {
    /// Attaches the floating Liquid Glass tab dock so scrolling content passes beneath it
    /// with a soft blurred edge instead of stopping above a dead bottom strip.
    @ViewBuilder
    func floatingPilotDock<Dock: View>(@ViewBuilder content: () -> Dock) -> some View {
        if #available(iOS 26.0, *) {
            self
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom, alignment: .center, spacing: 0) {
                    content()
                        .padding(.top, 6)
                        .padding(.bottom, 4)
                        .frame(maxWidth: .infinity)
                        .ignoresSafeArea(.container, edges: .horizontal)
                }
        } else {
            self.safeAreaInset(edge: .bottom, spacing: 0) {
                content()
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                    .frame(maxWidth: .infinity)
                    .ignoresSafeArea(.container, edges: .horizontal)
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
