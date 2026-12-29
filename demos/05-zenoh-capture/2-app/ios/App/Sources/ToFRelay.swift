import CoreBluetooth
import Foundation
import QuartzCore

// CoreBluetooth delegates and timers use the main queue.
final class ToFRelay: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private let service = CBUUID(string: "77420001-18f2-4af2-a21f-2fbda4200052")
    private let ranges = CBUUID(string: "77420002-18f2-4af2-a21f-2fbda4200052")
    private let clock = CBUUID(string: "77420003-18f2-4af2-a21f-2fbda4200052")
    private var central: CBCentralManager!
    private var board: CBPeripheral?
    private var clockInput: CBCharacteristic?
    private var timer: Timer?
    private var token: UInt32 = 0
    private var sent = 0.0
    private var samples: [(time: Double, tick: UInt32, rtt: Double)] = []
    private var bytes = [UInt8]()
    private var poses: [(time: Double, matrix: [Float], state: String)] = []

    func notePose(_ time: Double, _ matrix: [Float], _ state: String) {
        poses.append((time, matrix, state))
        poses.removeAll { time - $0.time > 1 }
    }

    func clearPoses() { poses.removeAll() }
    private let status: (String) -> Void
    private let publish: (Data) throws -> Void

    init(status: @escaping (String) -> Void, publish: @escaping (Data) throws -> Void) {
        self.status = status
        self.publish = publish
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    func stop() {
        central.delegate = nil
        if central.state == .poweredOn {
            central.stopScan()
            if let board { central.cancelPeripheralConnection(board) }
        }
        reset()
    }

    private func reset() {
        timer?.invalidate()
        timer = nil
        board?.delegate = nil
        board = nil
        clockInput = nil
        samples.removeAll()
        bytes.removeAll()
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        reset()
        guard central.state == .poweredOn else { status("请检查蓝牙及权限"); return }
        status("搜索 BeneToF")
        central.scanForPeripherals(withServices: [service])
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard board == nil else { return }
        central.stopScan()
        board = peripheral
        peripheral.delegate = self
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        centralManagerDidUpdateState(central)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        centralManagerDidUpdateState(central)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let s = p.services?.first(where: { $0.uuid == service }) else {
            central.cancelPeripheralConnection(p); return
        }
        p.discoverCharacteristics([ranges, clock], for: s)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        clockInput = s.characteristics?.first { $0.uuid == clock }
        guard clockInput != nil, let c = s.characteristics?.first(where: { $0.uuid == ranges }) else {
            central.cancelPeripheralConnection(p); return
        }
        p.setNotifyValue(true, for: c)
    }

    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard c.isNotifying else { central.cancelPeripheralConnection(p); return }
        status("已连接，正在对时")
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.ping() }
        ping()
    }

    private func ping() {
        guard let board, let clockInput else { return }
        token &+= 1
        var id = token.littleEndian
        sent = CACurrentMediaTime()
        board.writeValue(withUnsafeBytes(of: &id) { Data($0) }, for: clockInput, type: .withResponse)
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard c.uuid == ranges, let value = c.value, error == nil else { return }
        let b = Array(value)
        let now = CACurrentMediaTime()
        func word(_ a: [UInt8], _ i: Int) -> UInt32 {
            (0..<4).reduce(UInt32(0)) { $0 | (UInt32(a[i+$1]) << (8 * $1)) }
        }
        samples.removeAll { now - $0.time > 15 }
        if b.count == 16, word(b, 0) == UInt32.max {
            guard word(b, 4) == token else { return }
            let rx = word(b, 8)
            let rtt = now - sent - Double(word(b, 12) &- rx) / 1000
            guard rtt >= -0.001, rtt < 0.25 else { return }
            samples.append((sent + rtt / 2, rx, max(0, rtt)))
            if samples.count == 1 { status("已对时，等待 ToF 数据") }
            return
        }
        guard b.count >= 4, b[0] == 81, b[1] < 9, b.count == (b[1] == 8 ? 12 : 20) else { return }
        if b[1] == 0 { bytes.removeAll() }
        guard bytes.count == Int(b[1]) * 16,
              b[1] == 0 || (bytes[0] == b[2] && bytes[1] == b[3]) else { return }
        bytes.append(contentsOf: b.dropFirst(4))
        guard bytes.count == 136, let best = samples.min(by: { $0.rtt < $1.rtt }) else { return }
        let seq = word(bytes, 0), tick = word(bytes, 4)
        let ready = best.time + Double(Int32(bitPattern: tick &- best.tick)) / 1000
        guard (-0.1...0.5).contains(now - ready) else { return }
        var mm = [Int]()
        for i in stride(from: 8, to: 136, by: 2) {
            let raw = UInt16(bytes[i]) | (UInt16(bytes[i+1]) << 8)
            mm.append(Int(Int16(bitPattern: raw)))
        }
        let unix = Date().timeIntervalSince1970 + (ready - now)
        var record: [String: Any] = ["frame": seq, "device_ms": tick, "mm": mm,
            "valid": mm.filter { $0 >= 0 }.count, "timestamp_ns": UInt64(unix * 1e9),
            "phone_uptime_s": ready, "sync_rtt_ms": best.rtt * 1000, "ble_age_ms": (now-ready)*1000]
        if let closest = poses.min(by: { abs($0.time - ready) < abs($1.time - ready) }),
           abs(closest.time - ready) <= 0.05 {
            record["tracking_state"] = closest.state
            record["pose_delta_ms"] = (closest.time - ready) * 1000
            if closest.state == "normal" { record["camera_to_world"] = closest.matrix }
        }
        do {
            try publish(JSONSerialization.data(withJSONObject: record))
            status("帧 \(seq) · 对时 RTT \(Int(best.rtt*1000)) ms")
        } catch { status("ToF 发布失败") }
    }
}
