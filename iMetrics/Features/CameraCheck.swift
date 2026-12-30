#if DEBUG
import SwiftUI
import AVFoundation

private struct LiveCamera: UIViewRepresentable {
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
    let session: AVCaptureSession
    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let preview = view.layer as? AVCaptureVideoPreviewLayer
        preview?.videoGravity = .resizeAspect
        preview?.session = session
        return view
    }
    func updateUIView(_ uiView: Surface, context: Context) {}
}

@MainActor
private final class CameraRunner: ObservableObject {
    @Published var step = CameraStep.near
    @Published var capture: CameraCapture?
    @Published var photo: UIImage?
    @Published var ready = false
    @Published var message: String?
    @Published var requesting = false
    private var token = UUID()
    private var timeout: Task<Void, Never>?

    func open() {
        guard !PilotModel.device.simulator, !requesting, capture == nil else { return }
        reset()
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            requesting = true
            let id = token
            AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
                Task { @MainActor in
                    guard let self, self.token == id else { return }
                    self.requesting = false
                    self.message = allowed ? "Permission granted. Tap Open camera when ready." : "Camera access declined. You can continue other checks."
                }
            }
        case .authorized:
            let camera = CameraCapture()
            capture = camera
            let id = token
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(45))
                guard !Task.isCancelled, self?.token == id else { return }
                self?.reset("Camera timed out. Try again when ready.")
            }
            camera.start(step: step) { [weak self] event in
                Task { @MainActor in
                    guard let self, self.token == id else { return }
                    switch event {
                    case .ready: self.ready = true
                    case .failed: self.reset("Couldn’t capture a photo. Try again or skip.")
                    case .photo(let image):
                        self.reset()
                        self.photo = image
                    }
                }
            }
        case .denied: message = "Access is off. Review Camera in Settings or skip this check."
        case .restricted: message = "Camera access is restricted. You can skip this check."
        @unknown default: message = "Camera availability unknown."
        }
    }

    func reset(_ reason: String? = nil) {
        token = UUID()
        timeout?.cancel()
        capture?.stop()
        capture = nil
        photo = nil
        ready = false
        requesting = false
        message = reason
    }
}

struct CameraCheck: View {
    @ObservedObject var model: PilotModel
    @State private var choices: [CameraStep] = [.near, .front]
    @StateObject private var runner = CameraRunner()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if PilotModel.device.simulator {
                        InstrumentRow(title: "Camera requires a physical iPhone", symbol: "camera",
                                      detail: "No photo captured. Rear and front cameras remain unverified.").panel()
                    } else {
                        Picker("Lens", selection: Binding(get: {
                            runner.step == .far ? CameraStep.near : runner.step
                        }, set: { step in
                            runner.reset()
                            runner.step = step
                        })) {
                            ForEach(choices, id: \.self) { step in
                                Text(step == .near ? "Rear" : step.title).tag(step)
                            }
                        }.pickerStyle(.menu).disabled(runner.requesting)
                        .task {
                            guard let session = model.session else { return }
                            choices = CameraCapture.choices(scope: session.scope)
                            runner.step = InstrumentProgress(session).nextLens(in: choices)
                        }
                        Text(runner.step.title).font(.title2.bold())
                        if let photo = runner.photo {
                            Image(uiImage: photo).resizable().scaledToFit().frame(maxHeight: 320)
                                .accessibilityLabel("Temporary camera photo")
                            Text(runner.step.review + " Only your answer is saved.")
                            if runner.step == .near {
                                Button("Looks clear · Continue to far") { runner.reset(); runner.step = .far }
                                    .buttonStyle(.borderedProminent)
                            }
                            ForEach(runner.step.guide.answers.dropFirst(runner.step == .near ? 1 : 0), id: \.label) { answer in
                                Button(answer.label) { record(answer.label) }.frame(minHeight: 44)
                            }
                            Button("Retake photo") { runner.reset() }.frame(minHeight: 44)
                        } else {
                            Text(runner.step.instruction)
                            if let camera = runner.capture {
                                LiveCamera(session: camera.session).frame(height: 300).background(.black)
                                Button("Take photo") {
                                    guard canStart else { return }
                                    runner.ready = false
                                    camera.capture()
                                }.buttonStyle(.borderedProminent).disabled(!runner.ready)
                                Button("Cancel camera") { runner.reset() }.frame(minHeight: 44)
                            } else {
                                Text("With the owner’s permission, take temporary photos. No images are saved or uploaded.").font(.subheadline)
                                if let message = runner.message { Text(message).font(.headline) }
                                Button("Open camera") { if canStart { runner.open() } }
                                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(runner.requesting)
                                Button("Skip for now") { record("Skip for now") }.frame(minHeight: 44)
                            }
                        }
                    }
                }.pilotSheetContent()
            }
            .background(Theme.background)
            .navigationTitle("Camera").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { runner.reset(); dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Stop for safety") { runner.reset(); model.stopBeforeCapture(); dismiss() }
                }
            }
        }
        .onDisappear { runner.reset() }
        .onChange(of: phase) { _, value in
            if value == .background || (value == .inactive && !runner.requesting) {
                runner.reset("Camera paused. Reopen when ready.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            if model.hot { thermalStop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification)) { note in
            if let session = note.object as? AVCaptureSession, session === runner.capture?.session {
                runner.reset("Camera interrupted. Try again.")
            }
        }
    }

    private var canStart: Bool {
        guard !model.hot else { thermalStop(); return false }
        return phase == .active && !model.busy && !model.running && model.sameEnvironment &&
            !model.needsConsent && model.session?.stopped == false
    }

    private func thermalStop() {
        runner.reset()
        model.stopForThermalState()
        dismiss()
    }

    private func record(_ answer: String) {
        guard canStart, model.saveObservation(runner.step.guide.id, answer: answer) else { return }
        runner.reset()
        dismiss()
    }
}
#endif
