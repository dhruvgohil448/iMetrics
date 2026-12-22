
import SwiftUI
import MediaPlayer

struct VolumeButtonsTestView: View {
    @StateObject private var volumeManager = VolumeManager()
    @Binding var feature: TestFeature
    @Binding var isPresented: Bool

    private var isTestPassed: Bool {
        volumeManager.didPressUp && volumeManager.didPressDown
    }

    var body: some View {
        VStack(spacing: 30) {
            // Hidden MPVolumeView to suppress the system HUD
            HiddenVolumeView()
                .frame(width: 0, height: 0)

            VStack {
                Text("Volume Buttons Test")
                    .font(.largeTitle).bold()
                Text("Press the physical Volume Up and Volume Down buttons.")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 15) {
                ChecklistItem(title: "Volume Up Pressed", isChecked: volumeManager.didPressUp)
                ChecklistItem(title: "Volume Down Pressed", isChecked: volumeManager.didPressDown)
            }
            .padding()
            .background(.thinMaterial)
            .cornerRadius(12)

            Text("Current Volume: \(Int(volumeManager.currentVolume * 100))%")
                .font(.headline)

            Spacer()

            HStack(spacing: 16) {
                Button("Fail") { finishTest(didPass: false) }
                    .buttonStyle(SecondaryButtonStyle(color: .red))
                
                Button("Pass") { finishTest(didPass: true) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!isTestPassed)
                    .opacity(isTestPassed ? 1.0 : 0.5)
            }
        }
        .padding()
        .onAppear(perform: volumeManager.startObserving)
        .onDisappear(perform: volumeManager.stopObserving)
    }

    private func finishTest(didPass: Bool) {
        feature.status = didPass ? .passed : .failed
        isPresented = false
    }
}

// MARK: - Subviews
struct ChecklistItem: View {
    let title: String
    let isChecked: Bool

    var body: some View {
        HStack {
            Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isChecked ? .green : .secondary)
                .font(.title2)
            Text(title)
                .font(.headline)
        }
    }
}

// This UIViewRepresentable wraps MPVolumeView to hide the system volume HUD.
struct HiddenVolumeView: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let volumeView = MPVolumeView()
        volumeView.isHidden = false // The view itself must be in the hierarchy but can be visually hidden.
        volumeView.alpha = 0.0001 // Make it invisible
        return volumeView
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}
