
import Foundation

// MARK: - State Management
class TestManager: ObservableObject {
    @Published var testFeatures: [TestFeature] = [
        TestFeature(name: "Display", iconName: "display", description: "Test for dead pixels and color accuracy by cycling through different colors."),
        TestFeature(name: "Touchscreen", iconName: "hand.draw", description: "Check the entire touchscreen for responsiveness by drawing across the screen."),
        TestFeature(name: "Speaker", iconName: "speaker.wave.2", description: "Plays a sound to verify speaker functionality."),
        TestFeature(name: "Microphone", iconName: "mic", description: "Records and plays back audio to test the microphone."),
        TestFeature(name: "Torch", iconName: "flashlight.on.fill", description: "Toggles the flashlight to ensure it is working."),
        TestFeature(name: "Bluetooth", iconName: "dot.radiowaves.left.and.right", description: "Scans for nearby Bluetooth devices."),
        TestFeature(name: "Wi-Fi", iconName: "wifi", description: "Checks for Wi-Fi connectivity and signal strength."),
        TestFeature(name: "Cellular", iconName: "antenna.radiowaves.left.and.right", description: "Verifies the cellular network connection."),
        TestFeature(name: "Battery & Charging", iconName: "battery.100.bolt", description: "Displays battery health, level, and charging status."),
        TestFeature(name: "Cameras", iconName: "camera.rotate", description: "Tests both front and rear cameras, including flash and focus."),
        TestFeature(name: "Sensors", iconName: "gyroscope", description: "Checks motion and environmental sensors like the gyroscope, accelerometer, and compass."),
        TestFeature(name: "Buttons", iconName: "power", description: "Guides you to test the volume, power, and other physical buttons."),
        TestFeature(name: "Vibration", iconName: "iphone.gen2.radiowaves.left.and.right", description: "Triggers the device's haptic engine to test vibration."),
        TestFeature(name: "Face ID / Touch ID", iconName: "faceid", description: "Prompts for biometric authentication to verify Face ID or Touch ID."),
        TestFeature(name: "SIM Card", iconName: "simcard", description: "Detects the SIM card and displays carrier information."),
        TestFeature(name: "GPS", iconName: "location.circle", description: "Fetches the current GPS location to test the location services."),
        TestFeature(name: "NFC", iconName: "dot.radiowaves.right", description: "Checks for Near Field Communication hardware and readiness.")
    ]
}
