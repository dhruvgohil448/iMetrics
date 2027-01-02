#if DEBUG
import SwiftUI

extension Pattern {
    var color: Color {
        switch self {
        case .white: Color(white: 1)
        case .gray: Color(white: 0.5)
        case .black: Color(white: 0)
        case .red: Color(red: 1, green: 0, blue: 0)
        case .green: Color(red: 0, green: 1, blue: 0)
        case .blue: Color(red: 0, green: 0, blue: 1)
        }
    }
}

struct DisplayGuide: View {
    @ObservedObject var model: PilotModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    @State private var showing: Pattern?
    @State private var reviewing: Pattern?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let screen = model.screen {
                        Text(screen.rawValue + " display · User selected").font(.headline)
                    }
                    Text("Inspect the whole screen").font(.headline)
                    Text("Choose a color and look for lines, spots or uneven tint. Tap anywhere or use VoiceOver escape to return. Each color closes after 30 seconds.")
                    Text("Visual check only. Brightness stays unchanged.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if let pattern = reviewing {
                        review(pattern)
                    } else {
                        let columns = type.isAccessibilitySize ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 255), spacing: 14)]
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(Pattern.allCases) { pattern in
                                let last = model.session?.displayHistory.last { $0.pattern == pattern && $0.screen == model.screen }
                                Button {
                                    Task {
                                        if await model.beginPattern(pattern) { showing = pattern }
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle().fill(pattern.color).frame(width: 32, height: 32)
                                            .overlay(Circle().stroke(Theme.muted.opacity(0.5)))
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(pattern.rawValue.capitalized).font(.headline)
                                            Text(last?.response.rawValue ?? "Not viewed").font(.footnote)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    }.panel(14)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Show " + pattern.rawValue)
                                .accessibilityValue(last?.response.rawValue ?? "Not viewed")
                            }
                        }
                    }
                }
                .pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Display colors")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }.disabled(reviewing != nil)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety") { model.stopBeforeCapture() }.foregroundStyle(.red)
                }
            }
        }
        .interactiveDismissDisabled(reviewing != nil || model.busy)
        .disabled(model.busy)
        .fullScreenCover(item: $showing) { pattern in
            pattern.color
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { returnToReview(pattern) }
                .accessibilityElement()
                .accessibilityLabel("Close " + pattern.rawValue + " pattern")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { returnToReview(pattern) }
                .accessibilityAction(.escape) { returnToReview(pattern) }
                .background {
                    GeometryReader { proxy in
                        Color.clear.onChange(of: proxy.size) { _, _ in
                            if showing == pattern { save(pattern, .interrupted) }
                        }
                    }
                }
                .ignoresSafeArea()
                .presentationBackground(pattern.color)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .interactiveDismissDisabled()
                .task {
                    do { try await Task.sleep(for: .seconds(30)) } catch { return }
                    guard showing == pattern else { return }
                    save(pattern, .timedOut)
                }
        }
        .onChange(of: phase) { _, new in
            if new != .active, let pattern = showing ?? reviewing { save(pattern, .interrupted) }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { showing = nil; reviewing = nil; model.stopForThermalState() }
        }
        .onChange(of: model.session?.stopped) { _, stopped in if stopped == true { dismiss() } }
        .onChange(of: model.error) { _, error in if error != nil { dismiss() } }
    }

    private func returnToReview(_ pattern: Pattern) {
        guard showing == pattern, phase == .active else { return }
        showing = nil
        reviewing = pattern
    }

    private func save(_ pattern: Pattern, _ response: DisplayObservation.Response) {
        guard showing == pattern || reviewing == pattern else { return }
        showing = nil
        reviewing = nil
        model.savePattern(pattern, response: response)
    }

    private func review(_ pattern: Pattern) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What did you see on " + pattern.rawValue + "?").font(.title3.bold())
            ForEach([DisplayObservation.Response.clear, .lines, .pixels, .tint, .skipped], id: \.self) { response in
                Button(response.rawValue) { save(pattern, response) }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Theme.surface, in: Capsule())
                    .buttonStyle(.plain)
            }
        }
    }
}
#endif
