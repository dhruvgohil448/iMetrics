import Foundation
import UIKit

@MainActor
class BatteryManager: ObservableObject {
    @Published var level: Int?
    @Published var state: String = "Unknown"
    @Published var chargingType: String = "Not Charging"
    @Published var isLowPowerModeEnabled: Bool = false
    @Published var thermalState: String = "Unknown"

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        updateBatteryStatus()
    }

    func startMonitoring() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateBatteryStatus),
            name: UIDevice.batteryLevelDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateBatteryStatus),
            name: UIDevice.batteryStateDidChangeNotification,
            object: nil
        )
        updateBatteryStatus() // Initial update

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateBatteryStatus),
            name: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil
        )
    }

    func stopMonitoring() {
        NotificationCenter.default.removeObserver(
            self,
            name: UIDevice.batteryLevelDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.removeObserver(
            self,
            name: UIDevice.batteryStateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.removeObserver(
            self,
            name: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil
        )
    }

    @objc private func updateBatteryStatus() {
        let charge = UIDevice.current.batteryLevel
        level = (0...1).contains(charge) ? Int(charge * 100) : nil
        self.isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled

        switch ProcessInfo.processInfo.thermalState {
        case .nominal:
            self.thermalState = "Nominal"
        case .fair:
            self.thermalState = "Fair"
        case .serious:
            self.thermalState = "Serious"
        case .critical:
            self.thermalState = "Critical"
        @unknown default:
            self.thermalState = "Unknown"
        }

        switch UIDevice.current.batteryState {
        case .unplugged:
            self.state = "Unplugged"
            self.chargingType = "Not Charging"
        case .charging:
            self.state = "Charging"
            // Standard APIs don't distinguish between wired and wireless.
            // We'll label it generically.
            self.chargingType = "Wired/Wireless"
        case .full:
            self.state = "Full"
            self.chargingType = "Connected"
        default:
            self.state = "Unknown"
            self.chargingType = "Not Charging"
        }
    }
}
