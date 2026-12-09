import CoreBluetooth
import Foundation
import OpenBotNavKit

/// BLE link to the OpenBot ESP32 firmware.
///
/// Trimmed from demos/06-indoor-nav/2-app/ios/OpenBotAnchorNav/Robot/OpenBotBleLink.swift:
/// same service/characteristic UUIDs, same `c` command frames and the same
/// 250 ms heartbeat the firmware's watchdog needs. Scanning, connecting and
/// telemetry are kept; the navigation-only bits (map, sonar settings UI) are not.
final class RobotBle: NSObject, RobotLink {
    let telemetry = Telemetry(sourceName: "ble")

    var onStateChange: (() -> Void)?
    var onFound: ((String) -> Void)?

    private let serviceUuid = CBUUID(string: OpenBotProtocol.serviceUuid)
    private let rxUuid = CBUUID(string: OpenBotProtocol.charRxUuid)
    private let txUuid = CBUUID(string: OpenBotProtocol.charTxUuid)
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var rx: CBCharacteristic?
    private var tx: CBCharacteristic?
    private var heartbeat: Timer?
    private var telemetryStream = OpenBotTelemetryStream()
    private var lastWrite: TimeInterval = 0
    private var lastWasStop = true
    private var lastStopWrite: TimeInterval = 0
    private var connectWhenSeen: UUID?
    private var scanning = false
    private(set) var robotName = "未连接"

    private static let sonarInstalled = false

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: - connecting

    /// Connect to whatever OpenBot advertises. Called on launch and from the
    /// control strip, so a shoot only needs one tap after the car powers up.
    func connectOrScan() {
        guard central.state == .poweredOn else { return }
        if let peripheral, peripheral.state == .connected { return }
        scanning = true
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func reconnect() {
        if let peripheral, central.state == .poweredOn { central.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        rx = nil
        tx = nil
        telemetry.connected = false
        robotName = "未连接"
        onStateChange?()
        connectOrScan()
    }

    // MARK: - driving

    func drive(left: Double, right: Double) {
        guard let peripheral, let rx else { return }
        let now = Date().timeIntervalSince1970
        if now - lastWrite < 0.04 { return }
        lastWrite = now
        lastWasStop = left == 0 && right == 0
        write(OpenBotProtocol.ctrlCommand(left: left, right: right), to: peripheral, characteristic: rx)
    }

    func stop() {
        guard let peripheral, let rx else { return }
        let now = Date().timeIntervalSince1970
        guard !lastWasStop || now - lastStopWrite >= 0.25 else { return }
        lastWasStop = true
        lastStopWrite = now
        lastWrite = now
        write(OpenBotProtocol.ctrlCommand(left: 0, right: 0), to: peripheral, characteristic: rx, preferResponse: true)
    }

    func close() {
        stop()
        heartbeat?.invalidate()
        heartbeat = nil
        central?.stopScan()
        if let peripheral, central?.state == .poweredOn {
            let manager = central
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                manager?.cancelPeripheralConnection(peripheral)
            }
        }
        telemetry.connected = false
    }

    private func write(_ payload: Data, to peripheral: CBPeripheral, characteristic: CBCharacteristic, preferResponse: Bool = false) {
        let type: CBCharacteristicWriteType
        if preferResponse, characteristic.properties.contains(.write) {
            type = .withResponse
        } else if characteristic.properties.contains(.writeWithoutResponse) {
            type = .withoutResponse
        } else {
            type = .withResponse
        }
        if type == .withoutResponse && !peripheral.canSendWriteWithoutResponse { return }
        peripheral.writeValue(payload, for: characteristic, type: type)
    }
}

extension RobotBle: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            connectOrScan()
        case .unauthorized:
            robotName = "蓝牙未授权"
            onStateChange?()
        default:
            telemetry.connected = false
            onStateChange?()
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi: NSNumber
    ) {
        let advertised = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = advertised ?? peripheral.name ?? ""
        let matches = OpenBotProtocol.isOpenBotName(name) || (advertised == nil && peripheral.name == nil && peripheral.identifier == connectWhenSeen)
        guard matches else { return }
        onFound?(name.isEmpty ? "OpenBot" : name)
        guard self.peripheral == nil else { return }
        central.stopScan()
        scanning = false
        robotName = name.isEmpty ? "OpenBot" : name
        self.peripheral = peripheral
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
        onStateChange?()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        telemetryStream = OpenBotTelemetryStream()
        peripheral.discoverServices([serviceUuid])
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        heartbeat?.invalidate()
        heartbeat = nil
        telemetry.connected = false
        rx = nil
        tx = nil
        self.peripheral = nil
        robotName = "已断开"
        onStateChange?()
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        telemetry.connected = false
        self.peripheral = nil
        robotName = "连接失败"
        onStateChange?()
    }
}

extension RobotBle: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == serviceUuid {
            peripheral.discoverCharacteristics([rxUuid, txUuid], for: service)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == rxUuid { rx = characteristic }
            if characteristic.uuid == txUuid {
                tx = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        guard let rx, rx.properties.contains(.write) || rx.properties.contains(.writeWithoutResponse) else { return }
        telemetry.connected = true
        enableTelemetry(peripheral, rx: rx)
        onStateChange?()
    }

    private func enableTelemetry(_ peripheral: CBPeripheral, rx: CBCharacteristic) {
        var commands = [
            OpenBotProtocol.heartbeatCommand(intervalMs: 750),
            OpenBotProtocol.sensorStreamCommand(header: "v", intervalMs: 500),
            OpenBotProtocol.sensorStreamCommand(header: "w", intervalMs: 250),
        ]
        if Self.sonarInstalled {
            commands.append(OpenBotProtocol.sensorStreamCommand(header: "s", intervalMs: 250))
        }
        commands.append(OpenBotProtocol.featureCommand())
        for command in commands {
            write(command, to: peripheral, characteristic: rx, preferResponse: true)
        }
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self, self.telemetry.connected,
                  let peripheral = self.peripheral, let rx = self.rx else { return }
            self.write(OpenBotProtocol.heartbeatCommand(intervalMs: 750), to: peripheral, characteristic: rx)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == txUuid, let data = characteristic.value else { return }
        telemetryStream.receive(
            data,
            to: telemetry,
            nowS: Date().timeIntervalSince1970,
            sonarInstalled: Self.sonarInstalled
        )
    }
}
