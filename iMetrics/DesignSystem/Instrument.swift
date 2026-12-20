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
    var color = Theme.accent
    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(color)
            .frame(width: 36, height: 36)
            .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
            .accessibilityHidden(true)
    }
}

struct InstrumentRow: View {
    let title: String
    let symbol: String
    var detail: String? = nil
    var color = Theme.accent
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
    enum Art { case phone, stop, touch, pause, shield }
    let art: Art
    let eyebrow: String
    let title: String
    let detail: String
    @Environment(\.dynamicTypeSize) private var size
    private var warm: Bool { art == .stop || art == .pause }
    private var tint: Color {
        if art == .stop { return Color(red: 1, green: 0.47, blue: 0.43) }
        return art == .pause ? Color.orange : Color(red: 0.32, green: 0.75, blue: 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(eyebrow.uppercased())
                .font(.caption2.bold()).tracking(1.5).foregroundStyle(tint)
            Text(title).font(.title.bold()).tracking(-0.6).fixedSize(horizontal: false, vertical: true)
            Text(detail).font(.subheadline).foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(.trailing, size.isAccessibilitySize ? 0 : 100)
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .leading)
        .background(alignment: .trailing) {
            if !size.isAccessibilitySize {
                ZStack {
                    ForEach(0..<6, id: \.self) { i in
                        Circle().stroke(tint.opacity(0.23 - Double(i) * 0.032), lineWidth: 1)
                            .frame(width: CGFloat(84 + i * 34), height: CGFloat(84 + i * 34))
                    }
                    if art == .phone {
                        DeviceArtwork()
                    } else if art == .touch {
                        Image(systemName: "hand.draw.fill").font(.system(size: 44)).foregroundStyle(tint)
                    } else {
                        Image(systemName: art == .stop ? "exclamationmark.octagon.fill" :
                                art == .pause ? "pause.circle.fill" : "shield.lefthalf.filled")
                            .font(.system(size: 56))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(art == .shield ? tint : Color(red: 0.1, green: 0.1, blue: 0.16), tint)
                    }
                }
                .frame(width: 120)
                .accessibilityHidden(true)
            }
        }
        .background(
            RadialGradient(colors: [tint.opacity(warm ? 0.23 : 0.32), .clear],
                           center: .trailing, startRadius: 10, endRadius: 230)
        )
        .background(Color(red: 0.048, green: 0.092, blue: 0.17))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

private struct DeviceArtwork: View {
    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 17)
                .fill(LinearGradient(colors: [.white, .gray, .white, .gray],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .offset(x: -3, y: 2)
            RoundedRectangle(cornerRadius: 17).fill(.black)
                .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.6)))
            ZStack {
                LinearGradient(colors: [Color.indigo, Theme.accent, Color.cyan],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                ForEach(0..<7, id: \.self) { i in
                    Circle().stroke(.white.opacity(0.33), lineWidth: 1)
                        .frame(width: CGFloat(32 + i * 16)).offset(x: -24, y: 28)
                }
                Image(systemName: "waveform.path.ecg").font(.title).foregroundStyle(.white)
            }
            .frame(width: 63, height: 136)
            .clipShape(RoundedRectangle(cornerRadius: 14)).padding(4)
            Capsule().fill(.black).frame(width: 23, height: 6).padding(.top, 8)
        }
        .frame(width: 71, height: 144)
        .rotation3DEffect(.degrees(-16), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
        .rotationEffect(.degrees(12))
        .shadow(color: .black.opacity(0.35), radius: 8, x: -4, y: 6)
    }
}

struct CoveragePanel: View {
    let report: ReportSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Inspection coverage").font(.headline)
                Spacer()
                Text(report.scope.rawValue.capitalized).font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Theme.background, in: Capsule())
            }
            HStack(spacing: 0) {
                metric(report.tested, "Evaluated")
                Divider()
                metric(report.eligible - report.tested, "Unverified")
                Divider()
                metric(report.omitted.count, "Outside scope")
            }
            .fixedSize(horizontal: false, vertical: true)
            ProgressView(value: Double(report.tested), total: Double(max(report.eligible, 1)))
                .accessibilityLabel("Checks evaluated")
                .accessibilityValue("\(report.tested) of \(report.eligible)")
        }
        .panel()
    }

    private func metric(_ number: Int, _ name: String) -> some View {
        VStack(spacing: 3) {
            Text(number.formatted()).font(.title2.bold()).monospacedDigit()
            Text(name).font(.caption).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
