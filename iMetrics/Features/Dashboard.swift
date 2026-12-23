#if DEBUG
import SwiftUI

struct PilotDock: View {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @ObservedObject var model: PilotModel

    var body: some View {
        HStack(spacing: 2) {
            item(.home, "Home", "house")
            item(.inspect, "Inspect", "square.grid.2x2")
            item(.reports, "Reports", "doc.text")
        }
        .padding(5)
        .background(opaque ? AnyShapeStyle(Theme.surface) : AnyShapeStyle(.thinMaterial), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.solid.opacity(0.09)))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .padding(.bottom, 4)
        .disabled(model.busy || model.error != nil)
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
                .background(selected ? Theme.solid : .clear, in: RoundedRectangle(cornerRadius: 24))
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
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 20) {
                BrandHeader(action: settings)
                VStack(alignment: .leading, spacing: 6) {
                    Text((Registry.profile(for: PilotModel.device.model)?.name ?? (PilotModel.device.simulator ? "Simulator" : "Unconfirmed model")) + " · Development only")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    (Text("Inspect this\n") + Text("iPhone").bold() + Text(" today."))
                        .font(.system(.largeTitle, design: .rounded, weight: .regular))
                        .tracking(-1.2)
                        .accessibilityLabel("Inspect this iPhone")
                }
                Button(action: model.newInspection) {
                    HStack {
                        Text("New inspection").font(.body.weight(.medium))
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.title3)
                    }
                    .padding(.horizontal, 22)
                    .frame(minHeight: 60)
                    .background(Theme.solid.opacity(0.075), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New inspection")
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)
            .padding(.bottom, 22)
            .background(Theme.peach, in: UnevenRoundedRectangle(bottomLeadingRadius: 38, bottomTrailingRadius: 38))
            HStack {
                Text("Choose your plan").font(.headline)
                Spacer()
                Text("iOS " + UIDevice.current.systemVersion).font(.subheadline).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 22)
            let columns = type.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 150), spacing: 4)]
            LazyVGrid(columns: columns, spacing: 4) {
                plan(.quick, .quick, Theme.lilac)
                plan(.full, .full, Theme.yellow)
                tile("Safety guide", "Before testing", .safe, Theme.mint) { safetyInfo = true }
                tile("My reports", model.library.history.isEmpty ? "No saved reports" : "\(model.library.history.count) saved", .archive, Theme.peach) {
                    model.tab = .reports
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, -8)
            Text("After permission and safety, choose camera, audio, battery, motion, biometrics, display or touch. Sensor checks require a physical iPhone.")
                .font(.footnote).foregroundStyle(Theme.muted)
                .padding(.horizontal, 22)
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
                    }.padding(20)
                }
                .toolbar { Button("Done") { safetyInfo = false } }
            }.presentationDetents([.medium, .large])
        }
    }

    private func plan(_ scope: Scope, _ art: Sketch.Subject, _ color: Color) -> some View {
        let detail = scope == .quick ? "Core checks & guidance" : "Adds rotation & more guides"
        return tile(scope == .quick ? "Quick inspection" : "Full inspection", detail, art, color) {
            model.scope = scope
            model.newInspection()
        }
    }

    private func tile(_ title: String, _ detail: String, _ subject: Sketch.Subject, _ color: Color,
                      perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).tracking(-0.4).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(.caption).foregroundStyle(Theme.solid.opacity(0.8))
                HStack(alignment: .bottom, spacing: 0) {
                    Sketch(subject: subject).frame(maxWidth: 94).frame(height: 94).offset(x: -6, y: 1)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.body.weight(.medium))
                        .frame(width: 36, height: 36)
                        .background(Theme.solid.opacity(0.10), in: Circle())
                        .padding(.bottom, 14)
                }
            }
            .padding(.top, 18).padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 34))
        }.buttonStyle(.plain).multilineTextAlignment(.leading)
    }
}

struct BrandHeader: View {
    var showEnvironment = false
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
            VStack(alignment: .leading, spacing: 1) {
                Text("iMetrics").font(.headline).tracking(-0.5)
                if showEnvironment {
                    Text(PilotModel.device.simulator ? "Simulator · Development only" : "Development only")
                        .font(.caption).foregroundStyle(Theme.muted)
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
