
import SwiftUI
import AVFoundation

struct FlashlightTestView: View {
    @Binding var feature: TestFeature
    @Binding var isPresented: Bool
    
    @State private var testResult: TestStatus = .notRun
    @State private var errorMessage: String? = nil

    var body: some View {
        VStack(spacing: 20) {
            if testResult == .notRun {
                Text("The flashlight will turn on for 3 seconds.")
                    .font(.title2)
                    .multilineTextAlignment(.center)
                
                Button("Start Test") { runTest() }
                    .font(.headline)
            } else {
                Text(testResult == .passed ? "Test Passed ✅" : "Test Failed ❌")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .padding()
                }
                
                Text("Did the flashlight turn on correctly?")
                HStack(spacing: 40) {
                    Button("Yes") {
                        feature.status = .passed
                        isPresented = false
                    }
                    .buttonStyle(.borderedProminent)
                    
                    Button("No") {
                        feature.status = .failed
                        isPresented = false
                    }
                    .tint(.red)
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding()
        .onDisappear(perform: turnOffTorch) // Ensure torch is off when view disappears
    }

    private func runTest() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else {
            errorMessage = "This device does not have a flashlight."
            testResult = .failed
            feature.status = .failed
            return
        }

        do {
            try device.lockForConfiguration()
            try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            device.unlockForConfiguration()
            
            // Wait for 3 seconds then turn it off
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                turnOffTorch()
                testResult = .passed // Mark as passed, pending user confirmation
            }
        } catch {
            errorMessage = "Could not activate the flashlight: \(error.localizedDescription)"
            testResult = .failed
            feature.status = .failed
        }
    }
    
    private func turnOffTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        if device.isTorchActive {
            do {
                try device.lockForConfiguration()
                device.torchMode = .off
                device.unlockForConfiguration()
            } catch {
                // Handle error silently on exit
                print("Could not turn off torch: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Preview
#Preview {
    FlashlightTestView(
        feature: .constant(TestFeature(
            name: "Flashlight",
            iconName: "flashlight.on.fill",
            description: "Test the device's flashlight functionality"
        )), 
        isPresented: .constant(true)
    )
}
