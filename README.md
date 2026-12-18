# iMetrics

iMetrics is a SwiftUI iOS app for checking common iPhone hardware and system features from one place. Its home screen presents diagnostic checks in a grid and shows a status icon after a check has been completed.

## Requirements

- Xcode
- iOS 18.5 or later (the project deployment target is 18.5)
- An iPhone for hardware checks; some screens can also be previewed or run in the Simulator

## Run the app

1. Clone this repository and open `iMetrics.xcodeproj` in Xcode.
2. Select the `iMetrics` scheme.
3. Choose an iPhone or iOS Simulator destination.
4. Build and run the app.

The microphone check needs microphone and Speech Recognition access. iOS will ask for permission when the check is opened.

## Available checks

The app lists 45 diagnostic checks. The following entries currently open implemented test screens:

- **Multi-touch** — displays active touch points so multiple fingers can be checked.
- **Brightness** — raises brightness, then lets you adjust it and record Pass or Fail. The original brightness is restored when the screen closes.
- **Flashlight** — turns on the torch briefly and asks whether it worked.
- **Volume Buttons** — observes volume changes and asks you to press both physical volume buttons.
- **Microphone** — records speech and checks whether Speech Recognition can transcribe the displayed sentence.
- **Battery Health, Wired Charging, Wireless Charging** — these three entries share a battery status screen showing battery level, charging state, charging type, Low Power Mode, and thermal state.

The battery screen reports the information available through iOS; it does not read maximum battery capacity or distinguish wired charging from wireless charging. The multi-touch screen visualizes touches but does not currently offer a Pass/Fail control.

The other 37 listed checks currently open a “Test view not implemented” placeholder. They include display and rotation, speakers and headphones, vibration, cameras and flash, connectivity, sensors, buttons, biometrics, SIM and carrier, location and NFC, storage and performance, and charging port checks.

## Tests

The project contains unit and UI test targets in `iMetricsTests` and `iMetricsUITests`. Run them from Xcode with **Product → Test** after selecting a test destination.
