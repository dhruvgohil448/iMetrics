import SwiftUI

extension View {
    func panel(_ inset: CGFloat = 16) -> some View {
        padding(inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.ink.opacity(0.055)))
    }
}

struct IconTile: View {
    let symbol: String
    var color = Theme.solid
    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(color)
            .frame(width: 36, height: 36)
            .background(color.opacity(0.11), in: Circle())
            .accessibilityHidden(true)
    }
}

struct InstrumentRow: View {
    let title: String
    let symbol: String
    var detail: String? = nil
    var color = Theme.solid
    var chevron = false

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.ink)
                if let detail {
                    Text(detail).font(.subheadline).foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 0)
            if chevron {
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Theme.muted)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .multilineTextAlignment(.leading)
    }
}

struct InstrumentHero: View {
    enum Art { case phone, stop, touch, pause, shield, consent }
    let art: Art
    let eyebrow: String
    let title: String
    let detail: String
    var compact = false
    @Environment(\.dynamicTypeSize) private var size

    private var drawing: Sketch.Subject {
        switch art {
        case .stop, .shield: .safe
        case .pause, .consent: .archive
        case .phone, .touch: .quick
        }
    }

    private var background: Color {
        switch art {
        case .phone: Theme.peach
        case .shield, .consent: Theme.mint
        case .stop: Theme.coral
        case .touch: Theme.lilac
        case .pause: Theme.yellow
        }
    }

    var body: some View {
        HStack(spacing: compact ? 8 : 0) {
            VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                Label(eyebrow, systemImage: art == .stop ? "exclamationmark.triangle" : "circle.dotted")
                    .font((compact ? Font.caption : Font.subheadline).weight(.medium))
                Text(title)
                    .font(.system(compact ? .title2 : .title, design: .rounded, weight: .semibold))
                    .tracking(compact ? -0.6 : -0.9)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(compact ? .footnote : .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !size.isAccessibilitySize {
                Sketch(subject: drawing)
                    .frame(width: compact ? 60 : 88, height: compact ? 60 : 88)
            }
        }
        .foregroundStyle(Theme.solid)
        .padding(compact ? 16 : 22)
        .background(background, in: RoundedRectangle(cornerRadius: compact ? 26 : 32))
    }
}

struct CoveragePanel: View {
    let report: ReportSnapshot
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            HStack {
                Text("Inspection coverage").font(compact ? .subheadline.bold() : .headline)
                Spacer()
                Text(report.scope.rawValue.capitalized).font(.caption.bold())
                    .padding(.horizontal, compact ? 10 : 12).padding(.vertical, compact ? 4 : 6).background(Theme.lilac, in: Capsule())
            }
            HStack(alignment: .bottom, spacing: compact ? 8 : 10) {
                Text("\(report.tested)").font(.system(compact ? .title : .largeTitle, design: .rounded)).monospacedDigit()
                Text("of \(report.eligible) evaluated").font(compact ? .footnote : .subheadline).padding(.bottom, compact ? 3 : 5)
            }
            Canvas { canvas, size in
                let columns = Int(ceil(Double(report.eligible) / 3))
                let step = min(size.height / 3, size.width / CGFloat(max(1, columns)))
                for index in 0..<report.eligible {
                    let rect = CGRect(x: CGFloat(index % columns) * step, y: CGFloat(index / columns) * step,
                                      width: step - 1, height: step - 1)
                    let path = Path(ellipseIn: rect)
                    if index < report.tested {
                        canvas.fill(path, with: .color(Theme.solid))
                    } else {
                        canvas.stroke(Path(ellipseIn: rect.insetBy(dx: 0.6, dy: 0.6)), with: .color(Theme.solid.opacity(0.24)), lineWidth: 1)
                    }
                }
            }
            .frame(height: compact ? (report.eligible > 60 ? 28 : 36) : (report.eligible > 60 ? 36 : 51))
            .accessibilityHidden(true)
            Text("\(report.eligible - report.tested) unverified  ·  \(report.omitted.count) outside scope")
                .font(compact ? .caption : .subheadline).foregroundStyle(Theme.muted)
        }
        .panel(compact ? 14 : 20)
    }
}
