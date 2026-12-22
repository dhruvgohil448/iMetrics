import SwiftUI

// MARK: - Detail View
struct TestDetailView: View {
    @Binding var feature: TestFeature
    @State private var isPresentingTest = false

    var body: some View {
        VStack(spacing: 20) {
            // Display current status
            if feature.status != .notRun {
                Text("Status: \(feature.status.rawValue)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(feature.status == .passed ? .green : .red)
            }
            
            Image(systemName: feature.iconName)
                .font(.system(size: 60))
                .foregroundColor(.accentColor)
            
            Text(feature.name)
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text(feature.description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Spacer()
            
            Button(action: { isPresentingTest = true }) {
                Text(feature.status == .notRun ? "Start Test" : "Run Test Again")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.accentColor)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
        }
        .navigationTitle(feature.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isPresentingTest) {
            // Use a switch to present the correct test view
            switch feature.name {
            case "Multi-touch":
                MultiTouchTestView()
            case "Brightness":
                BrightnessTestView(feature: $feature, isPresented: $isPresentingTest)
            case "Flashlight":
                FlashlightTestView(feature: $feature, isPresented: $isPresentingTest)
            case "Volume Buttons":
                VolumeButtonsTestView(feature: $feature, isPresented: $isPresentingTest)
            case "Battery Health", "Wired Charging", "Wireless Charging":
                BatteryHealthView(feature: $feature, isPresented: $isPresentingTest)
            case "Microphone":
                MicrophoneTestView(isPresented: $isPresentingTest)
            default:
                Text("Test view not implemented for \(feature.name)")
                    .padding()
                    .onAppear {
                        // Auto-close after 2 seconds if test view not implemented
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            isPresentingTest = false
                        }
                    }
            }
        }
    }
}

// MARK: - Preview
#Preview {
    NavigationView {
        TestDetailView(feature: .constant(TestFeature(
            name: "Test Feature",
            iconName: "star.fill",
            description: "This is a test feature description."
        )))
    }
}
