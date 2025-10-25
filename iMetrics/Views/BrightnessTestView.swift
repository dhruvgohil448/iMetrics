import SwiftUI

struct BrightnessTestView: View {
    @Binding var feature: TestFeature
    @Binding var isPresented: Bool

    // State variables to manage the test flow
    @State private var testState: BrightnessTestState = .idle
    @State private var originalBrightness = UIScreen.main.brightness
    @State private var currentBrightness = UIScreen.main.brightness

    enum BrightnessTestState {
        case idle, testing, manual
    }

    var body: some View {
        VStack(spacing: 20) {
            switch testState {
            case .idle:
                IdleView()
            case .testing:
                TestingView()
            case .manual:
                ManualAdjustmentView(brightness: $currentBrightness)
            }

            Spacer()

            ActionButtons()
        }
        .padding()
        .onAppear(perform: setupView)
        .onDisappear(perform: cleanupView)
        .onChange(of: currentBrightness) { _, newValue in
            UIScreen.main.brightness = newValue
        }
    }

    // MARK: - Subviews
    @ViewBuilder
    private func IdleView() -> some View {
        VStack {
            Text("Brightness Test")
                .font(.largeTitle).bold()
            Text("The screen will be set to maximum brightness for 3 seconds.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private func TestingView() -> some View {
        VStack {
            Text("Setting brightness to maximum...")
            ProgressView()
                .progressViewStyle(.circular)
                .scaleEffect(1.5)
                .padding()
        }
    }

    @ViewBuilder
    private func ManualAdjustmentView(brightness: Binding<CGFloat>) -> some View {
        VStack {
            Text("Is the screen clearly visible at full brightness?")
                .multilineTextAlignment(.center)
            Text("You can now adjust the slider to test manual control.")
                .font(.caption)
                .foregroundColor(.secondary)
            
            Slider(value: brightness, in: 0.0...1.0)
                .padding()
            
            Text("\(Int(brightness.wrappedValue * 100))%")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private func ActionButtons() -> some View {
        VStack {
            if testState == .idle {
                Button("Start Test", action: startTest)
                    .buttonStyle(PrimaryButtonStyle())
            }

            if testState == .manual {
                HStack(spacing: 16) {
                    Button("Fail") { finishTest(didPass: false) }
                        .buttonStyle(SecondaryButtonStyle(color: .red))
                    
                    Button("Pass") { finishTest(didPass: true) }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
    }

    // MARK: - Test Logic
    private func setupView() {
        originalBrightness = UIScreen.main.brightness
        currentBrightness = originalBrightness
    }

    private func startTest() {
        testState = .testing
        withAnimation { UIScreen.main.brightness = 1.0 }

        // After 3 seconds, move to manual adjustment
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            currentBrightness = 1.0
            testState = .manual
        }
    }

    private func finishTest(didPass: Bool) {
        feature.status = didPass ? .passed : .failed
        isPresented = false
    }

    private func cleanupView() {
        // Restore original brightness when the view is dismissed
        UIScreen.main.brightness = originalBrightness
    }
}

// MARK: - Button Styles
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fontWeight(.bold)
            .foregroundColor(.white)
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.accentColor)
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var color: Color = .gray
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fontWeight(.bold)
            .foregroundColor(color)
            .padding()
            .frame(maxWidth: .infinity)
            .background(color.opacity(0.2))
            .cornerRadius(12)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
    }
}

// MARK: - Preview
#Preview {
    BrightnessTestView(
        feature: .constant(TestFeature(
            name: "Brightness",
            iconName: "sun.max.fill",
            description: "Test the screen brightness adjustment"
        )), 
        isPresented: .constant(true)
    )
}