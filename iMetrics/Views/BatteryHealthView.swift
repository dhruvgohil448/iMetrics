import SwiftUI

struct BatteryHealthView: View {
    @StateObject private var batteryManager = BatteryManager()
    @Binding var feature: TestFeature
    @Binding var isPresented: Bool

    var body: some View {
        VStack(spacing: 20) {
            Text("Battery & Charging")
                .font(.largeTitle).bold()

            VStack(alignment: .leading, spacing: 15) {
                InfoRow(label: "Battery Level", value: "\(batteryManager.level)%")
                InfoRow(label: "Charging Status", value: batteryManager.state)
                InfoRow(label: "Charging Type", value: batteryManager.chargingType)
                InfoRow(label: "Low Power Mode", value: batteryManager.isLowPowerModeEnabled ? "On" : "Off")
                InfoRow(label: "Thermal State", value: batteryManager.thermalState)
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .cornerRadius(12)

            Spacer()

            Text("Plug in your device to see the charging status update.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Done") { finishTest() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding()
        .onAppear {
            batteryManager.startMonitoring()
        }
        .onDisappear {
            batteryManager.stopMonitoring()
        }
    }

    private func finishTest() {
        // The test is informational, so we can mark it as passed.
        feature.status = .passed
        isPresented = false
    }
}

struct InfoRow: View {
    var label: String
    var value: String

    var body: some View {
        HStack {
            Text(label)
                .fontWeight(.medium)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}

#Preview {
    BatteryHealthView(
        feature: .constant(TestFeature(
            name: "Battery Health",
            iconName: "battery.100",
            description: "Displays battery health, level, and charging status."
        )),
        isPresented: .constant(true)
    )
}
