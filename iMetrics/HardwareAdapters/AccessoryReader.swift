#if DEBUG
import CoreBluetooth
import CoreNFC
import Combine

// Both delegates use the main queue. Reject callbacks from earlier attempts.
@MainActor
final class AccessoryReader: NSObject, ObservableObject, @preconcurrency CBCentralManagerDelegate,
                             @preconcurrency CBPeripheralDelegate, @preconcurrency NFCNDEFReaderSessionDelegate {
    @Published private(set) var status = ""
    @Published private(set) var result: AccessoryRead?
    @Published private(set) var options: [CBPeripheral] = []
    @Published private(set) var running = false
    private var central: CBCentralManager?
    private var selected: CBPeripheral?
    private var reader: NFCNDEFReaderSession?
    private var timeout: Task<Void, Never>?
    private let battery = CBUUID(string: "180F")
    private let level = CBUUID(string: "2A19")

    func start(_ check: AccessoryRead) {
        stop()
        guard AccessoryRead.supported.contains(check), !PilotModel.device.simulator else { return }
        running = true
        switch check {
        case .bluetooth:
            status = "Looking for connected accessories…"
            central = CBCentralManager(delegate: self, queue: .main,
                                       options: [CBCentralManagerOptionShowPowerAlertKey: false])
        case .nfc:
            guard NFCNDEFReaderSession.readingAvailable else {
                stop("NFC reading is unavailable on this device.")
                return
            }
            status = "Waiting for a test tag…"
            reader = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: true)
            reader?.alertMessage = "Hold the top of this iPhone near your NDEF test tag."
            reader?.begin()
        }
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            self?.stop("No reading in 30 seconds. Try again.")
        }
    }

    func stop(_ message: String = "") {
        timeout?.cancel()
        timeout = nil
        central?.delegate = nil
        selected?.delegate = nil
        if let selected { central?.cancelPeripheralConnection(selected) }
        central = nil
        selected = nil
        options = []
        let previous = reader
        reader = nil
        previous?.invalidate()
        running = false
        result = nil
        status = message
    }

    private func received(_ check: AccessoryRead) {
        stop(check.label + ". Hardware remains unverified.")
        result = check
    }

    func centralManagerDidUpdateState(_ manager: CBCentralManager) {
        guard manager === central else { return }
        switch manager.state {
        case .poweredOn:
            guard selected == nil else { return }
            let connected = manager.retrieveConnectedPeripherals(withServices: [battery])
            let named = Dictionary(grouping: connected, by: { $0.name ?? "" })
            options = connected.filter {
                guard let name = $0.name, !name.isEmpty else { return false }
                return named[name]?.count == 1
            }
            if options.isEmpty { stop("Connect a named BLE accessory with a Battery Service, then retry.") }
            else { status = "Select only your known accessory." }
        case .unknown: break
        case .poweredOff: stop("Turn on Bluetooth in Settings and retry.")
        case .unauthorized: stop("Bluetooth permission is unavailable. Check Settings.")
        default: stop("Bluetooth is unavailable. Try again later.")
        }
    }

    func choose(_ peripheral: CBPeripheral) {
        guard options.contains(where: { $0 === peripheral }), selected == nil else { return }
        options = []
        selected = peripheral
        peripheral.delegate = self
        status = "Reading accessory battery…"
        central?.connect(peripheral)
    }

    func centralManager(_ manager: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard manager === central, selected === peripheral else { return }
        peripheral.discoverServices([battery])
    }

    func centralManager(_ manager: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if manager === central && selected === peripheral { stop("Couldn’t connect. Try again.") }
    }

    func centralManager(_ manager: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if manager === central && selected === peripheral { stop("Accessory disconnected.") }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard selected === peripheral else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == battery }) else {
            stop("Battery Service unavailable.")
            return
        }
        peripheral.discoverCharacteristics([level], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard selected === peripheral, service.uuid == battery else { return }
        guard error == nil, let value = service.characteristics?.first(where: {
            $0.uuid == level && $0.properties.contains(.read)
        }) else { stop("Battery level unavailable."); return }
        peripheral.readValue(for: value)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard selected === peripheral, characteristic.uuid == level, characteristic.service?.uuid == battery else { return }
        guard error == nil, AccessoryRead.validBattery(characteristic.value) else {
            stop("No valid battery data received.")
            return
        }
        received(.bluetooth)
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        guard session === reader else { return }
        guard messages.count == 1, messages[0].records.contains(where: { $0.typeNameFormat != .empty }) else {
            stop("Use one NDEF test tag with a message.")
            return
        }
        received(.nfc)
    }

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        guard session === reader else { return }
        reader = nil
        stop("NFC session ended without a reading.")
    }
}
#endif
