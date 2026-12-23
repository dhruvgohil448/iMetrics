import Foundation

// MARK: - State Management
class TestManager: ObservableObject {
    @Published var testFeatures: [TestFeature] = [
        // Display & Touch
        TestFeature(name: "Multi-touch", iconName: "hand.tap.fill", description: "Verify that the screen can detect multiple fingers at once."),
        TestFeature(name: "Dead Pixels", iconName: "display", description: "Test for dead pixels by cycling through different colors."),
        TestFeature(name: "Brightness", iconName: "sun.max.fill", description: "Check if the screen brightness can be adjusted."),
        TestFeature(name: "Screen Rotation", iconName: "iphone.and.arrow.forward", description: "Verify that the screen rotates between portrait and landscape."),

        // Audio & Vibration
        TestFeature(name: "Speaker", iconName: "speaker.wave.2.fill", description: "Plays a sound to verify speaker functionality."),
        TestFeature(name: "Microphone", iconName: "mic.fill", description: "Tests the microphone using speech recognition."),
        TestFeature(name: "Ear Speaker", iconName: "ear.fill", description: "Test the speaker used for phone calls."),
        TestFeature(name: "Headphone Jack", iconName: "headphones", description: "Test the audio output via the headphone jack or Lightning port."),
        TestFeature(name: "Vibration", iconName: "iphone.gen2.radiowaves.left.and.right", description: "Triggers the device's haptic engine to test vibration."),

        // Camera
        TestFeature(name: "Rear Camera", iconName: "camera.fill", description: "Test the main camera by taking a photo."),
        TestFeature(name: "Front Camera", iconName: "camera.on.rectangle.fill", description: "Test the selfie camera."),
        TestFeature(name: "Autofocus", iconName: "viewfinder", description: "Verify that the camera can focus automatically."),
        TestFeature(name: "Flash", iconName: "bolt.fill", description: "Test the camera's LED flash."),

        // Torch
        TestFeature(name: "Flashlight", iconName: "flashlight.on.fill", description: "Toggles the flashlight to ensure it is working."),

        // Network & Connectivity
        TestFeature(name: "Wi-Fi", iconName: "wifi", description: "Checks for Wi-Fi connectivity and signal strength."),
        TestFeature(name: "Cellular", iconName: "antenna.radiowaves.left.and.right", description: "Verifies the cellular network connection."),
        TestFeature(name: "Bluetooth", iconName: "dot.radiowaves.left.and.right", description: "Scans for nearby Bluetooth devices."),
        TestFeature(name: "Hotspot", iconName: "personalhotspot", description: "Test the personal hotspot functionality."),
        TestFeature(name: "AirDrop", iconName: "square.and.arrow.up", description: "Check if AirDrop is available and can be enabled."),

        // Battery & Charging
        TestFeature(name: "Battery Health", iconName: "battery.100", description: "Displays battery health, level, and charging status."),
        TestFeature(name: "Wired Charging", iconName: "bolt.horizontal.circle.fill", description: "Detect if the device is charging via a cable."),
        TestFeature(name: "Wireless Charging", iconName: "bolt.fill.batteryblock", description: "Detect if the device is charging wirelessly."),
        TestFeature(name: "Fast Charging", iconName: "bolt.badge.a.fill", description: "Verify if fast charging is active."),

        // Sensors
        TestFeature(name: "Proximity Sensor", iconName: "sensor.tag.radiowaves.forward.fill", description: "Test the sensor that turns off the screen during calls."),
        TestFeature(name: "Accelerometer", iconName: "move.3d", description: "Detect device movement and tilt."),
        TestFeature(name: "Gyroscope", iconName: "gyroscope", description: "Detect device orientation and rotation."),
        TestFeature(name: "Compass", iconName: "safari.fill", description: "Test the magnetometer and compass functionality."),
        TestFeature(name: "Ambient Light", iconName: "light.max", description: "Check the sensor that adjusts screen brightness automatically."),

        // Buttons & Switches
        TestFeature(name: "Volume Buttons", iconName: "speaker.plus.fill", description: "Guides you to test the volume up and down buttons."),
        TestFeature(name: "Power Button", iconName: "power", description: "Detect a press of the power/side button."),
        TestFeature(name: "Mute Switch", iconName: "bell.slash.fill", description: "Detect if the mute switch is on or off."),
        TestFeature(name: "Home Button", iconName: "house.circle.fill", description: "Test the Home button if available."),

        // Biometrics
        TestFeature(name: "Face ID", iconName: "faceid", description: "Prompts for biometric authentication to verify Face ID."),
        TestFeature(name: "Touch ID", iconName: "touchid", description: "Prompts for biometric authentication to verify Touch ID."),

        // SIM & Carrier
        TestFeature(name: "SIM Card", iconName: "simcard.fill", description: "Detects the SIM card and displays carrier information."),
        TestFeature(name: "Carrier Info", iconName: "network", description: "Display detailed carrier information."),

        // Location & NFC
        TestFeature(name: "GPS", iconName: "location.circle.fill", description: "Fetches the current GPS location to test the location services."),
        TestFeature(name: "NFC", iconName: "dot.radiowaves.right", description: "Checks for Near Field Communication hardware and readiness."),

        // Performance & System
        TestFeature(name: "Storage", iconName: "externaldrive.fill", description: "Check the available and used storage space."),
        TestFeature(name: "CPU", iconName: "cpu", description: "Run a quick benchmark to test CPU performance."),
        TestFeature(name: "RAM Usage", iconName: "memorychip.fill", description: "Check the current memory usage."),
        TestFeature(name: "Temperature", iconName: "thermometer.sun.fill", description: "Check the device's internal temperature."),

        // Additional Hardware
        TestFeature(name: "Loudspeaker/Earpiece", iconName: "speaker.circle.fill", description: "Test the loudspeaker and earpiece separately."),
        TestFeature(name: "Headset Detection", iconName: "earpods", description: "Detect when a wired or Bluetooth headset is connected."),
        TestFeature(name: "Charging Port", iconName: "bolt.horizontal.fill", description: "Inspect the charging port for connectivity issues.")
    ]
}