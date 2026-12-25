import ARKit
import Flutter
import Foundation
import UIKit

public final class ZenohBridge: NSObject, FlutterStreamHandler {
    public static let methodChannelName = "io.openbene.app/zenoh/methods"
    public static let eventChannelName = "io.openbene.app/zenoh/events"

    private var eventSink: FlutterEventSink?
    private var transport: OpenBeneTransport?
    private var arCapture: ARCaptureController?
    private var syntheticCapture: SyntheticCapture?
    private let motion = MotionSampler()
    private var statsTimer: Timer?
    private var sensorTimer: Timer?
    private var settings = CaptureSettings()
    private var lastBytes: UInt64 = 0
    private var lastStatsAt = Date()
    private var latestFPS: Double = 0
    private var latestEncodeMs: Double = 0
    private var latestWidth: Int = 0
    private var latestHeight: Int = 0
    private var latestSource: String = "none"
    private var pendingAccel: Vector3Sample?
    private var pendingGyro: Vector3Sample?
    private var sequence: Int64 = 0

    public override init() {
        super.init()
        UIDevice.current.isBatteryMonitoringEnabled = true
        motion.onSample = { [weak self] accel, gyro in
            self?.pendingAccel = accel
            self?.pendingGyro = gyro
        }
    }

    public func register(with registrar: FlutterPluginRegistrar) {
        let methodChannel = FlutterMethodChannel(
            name: Self.methodChannelName,
            binaryMessenger: registrar.messenger()
        )
        methodChannel.setMethodCallHandler { [weak self] call, result in
            self?.handle(call, result: result)
        }
        let eventChannel = FlutterEventChannel(
            name: Self.eventChannelName,
            binaryMessenger: registrar.messenger()
        )
        eventChannel.setStreamHandler(self)
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "connect":
            let endpoint = args["endpoint"] as? String ?? ""
            let robotId = args["robotId"] as? String ?? "rtr520"
            connect(endpoint: endpoint, robotId: robotId)
            result(nil)
        case "disconnect":
            disconnect()
            result(nil)
        case "startCapture":
            settings = CaptureSettings(
                width: (args["width"] as? NSNumber)?.doubleValue ?? 1280,
                height: (args["height"] as? NSNumber)?.doubleValue ?? 720,
                fps: (args["fps"] as? NSNumber)?.doubleValue ?? 15,
                includeRGB: args["sendRgb"] as? Bool ?? true,
                includeDepth: args["sendDepth"] as? Bool ?? true,
                includeConfidence: args["sendConfidence"] as? Bool ?? true,
                includePose: args["sendPose"] as? Bool ?? true,
                includeIMU: args["sendImu"] as? Bool ?? true,
                includeBattery: args["sendBattery"] as? Bool ?? true,
                legacyVideo: args["legacyVideo"] as? Bool ?? false,
                useSynthetic: args["useSynthetic"] as? Bool ?? false
            )
            startCapture()
            result(nil)
        case "stopCapture":
            stopCapture()
            result(nil)
        case "startSession":
            transport?.publishSession(kind: .start)
            emit(["event": "state", "message": "已发送 MCAP 录制开始事件"])
            result(nil)
        case "stopSession":
            transport?.publishSession(kind: .stop)
            emit(["event": "state", "message": "已发送 MCAP 录制停止事件"])
            result(nil)
        case "publishTelemetry":
            if let transport {
                let voltage = (args["voltage"] as? NSNumber)?.doubleValue ?? 0
                let leftRpm = (args["leftRpm"] as? NSNumber)?.doubleValue ?? 0
                let rightRpm = (args["rightRpm"] as? NSNumber)?.doubleValue ?? 0
                // sonarCm is always nil by product requirement.
                transport.publish(
                    telemetry: TelemetryMessage(
                        voltage: voltage,
                        leftRPM: leftRpm,
                        rightRPM: rightRpm,
                        sonarCm: nil,
                        timestampMs: Int64(Date().timeIntervalSince1970 * 1000)
                    )
                )
            }
            result(nil)
        case "loopbackDrive":
            let left = (args["left"] as? NSNumber)?.doubleValue ?? 0.4
            let right = (args["right"] as? NSNumber)?.doubleValue ?? 0.4
            sequence += 1
            emit([
                "event": "command",
                "cmd": "drive",
                "left": left,
                "right": right,
                "seq": sequence,
                "sentAtMs": Int64(Date().timeIntervalSince1970 * 1000),
                "ttlMs": 250,
            ])
            result(nil)
        case "loopbackStop":
            sequence += 1
            emit([
                "event": "command",
                "cmd": "stop",
                "seq": sequence,
                "sentAtMs": Int64(Date().timeIntervalSince1970 * 1000),
            ])
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func connect(endpoint: String, robotId: String) {
        disconnect()
        let config = ZenohTransportConfig(
            robotID: robotId,
            endpoint: endpoint,
            publishLegacyVideo: settings.legacyVideo
        )
        let session = PicoZenohSession(endpoint: config.endpoint, mode: .client)
        let transport = OpenBeneTransport(config: config, session: session)
        transport.onCommand = { [weak self] command in
            guard let self else { return }
            switch command {
            case .drive(let left, let right, let seq, let sentAtMs, let ttlMs):
                self.emit([
                    "event": "command",
                    "cmd": "drive",
                    "left": left,
                    "right": right,
                    "seq": seq,
                    "sentAtMs": sentAtMs,
                    "ttlMs": ttlMs,
                ])
            case .stop(let seq, let sentAtMs):
                self.emit([
                    "event": "command",
                    "cmd": "stop",
                    "seq": seq,
                    "sentAtMs": sentAtMs,
                ])
            case .unknown(let reason):
                self.emit(["event": "command", "cmd": "unknown", "reason": reason])
            }
        }
        do {
            try transport.start()
            self.transport = transport
            lastBytes = 0
            lastStatsAt = Date()
            statsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                self?.emitStats()
            }
            emit([
                "event": "state",
                "connected": true,
                "message": "已连接 \(config.endpoint) (zenoh-pico \(PicoZenohSession.zenohVersion))",
            ])
        } catch {
            emit([
                "event": "state",
                "connected": false,
                "message": "连接失败：\(error.localizedDescription)",
            ])
        }
    }

    private func disconnect() {
        stopCapture()
        statsTimer?.invalidate()
        statsTimer = nil
        transport?.stop()
        transport = nil
        emit(["event": "state", "connected": false, "message": "已断开"])
    }

    private func startCapture() {
        stopCapture()
        guard let transport else { return }

        if settings.includeIMU {
            motion.start()
        }
        if settings.includeIMU || settings.includeBattery {
            sensorTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                self?.publishSensors()
            }
        }

        if !settings.includeRGB {
            emit(["event": "state", "message": "仅发送传感器数据"])
            return
        }

        if settings.useSynthetic || !ARWorldTrackingConfiguration.isSupported {
            latestSource = "synthetic"
            latestWidth = 640
            latestHeight = 480
            let generator = SyntheticCapture(
                settings: settings,
                onFrame: { frame in transport.publish(frame: frame) },
                onStats: { [weak self] ms in
                    self?.latestEncodeMs = ms
                    self?.latestFPS = self?.settings.fps ?? 0
                }
            )
            syntheticCapture = generator
            generator.start()
            emit(["event": "state", "message": "合成测试帧 640×480 @\(Int(settings.fps))fps"])
        } else {
            latestSource = "arkit"
            let controller = ARCaptureController(
                settings: settings,
                onFrame: { frame in transport.publish(frame: frame) },
                onStatus: { [weak self] message in
                    self?.emit(["event": "state", "message": message])
                },
                onStats: { [weak self] stats in
                    self?.latestFPS = stats.measuredFPS
                    self?.latestEncodeMs = stats.averageEncodeMs
                    self?.latestWidth = stats.width
                    self?.latestHeight = stats.height
                    self?.latestSource = stats.intrinsicsSource
                }
            )
            arCapture = controller
            controller.start()
        }
    }

    private func stopCapture() {
        arCapture?.stop()
        arCapture = nil
        syntheticCapture?.stop()
        syntheticCapture = nil
        motion.stop()
        sensorTimer?.invalidate()
        sensorTimer = nil
        latestFPS = 0
    }

    private func publishSensors() {
        guard let transport else { return }
        let accel = settings.includeIMU ? pendingAccel : nil
        let gyro = settings.includeIMU ? pendingGyro : nil
        pendingAccel = nil
        pendingGyro = nil
        let level = UIDevice.current.batteryLevel
        let battery: Double? = (settings.includeBattery && level >= 0) ? Double(level) : nil
        if accel != nil || gyro != nil || battery != nil {
            transport.publish(
                sensors: SensorSamples(
                    accelerometer: accel,
                    gyroscope: gyro,
                    batteryLevel: battery,
                    timestampMs: Int64(Date().timeIntervalSince1970 * 1000)
                )
            )
        }
    }

    private func emitStats() {
        guard let transport else { return }
        let stats = transport.statistics()
        let now = Date()
        let elapsed = max(0.001, now.timeIntervalSince(lastStatsAt))
        let delta = Double(stats.bytesSent &- min(stats.bytesSent, lastBytes))
        let mbps = delta / elapsed / 1_000_000
        lastBytes = stats.bytesSent
        lastStatsAt = now
        emit([
            "event": "stats",
            "measuredFps": latestFPS,
            "megabytesPerSecond": mbps,
            "framesSent": stats.framesSent,
            "framesDropped": stats.framesDropped,
            "width": latestWidth,
            "height": latestHeight,
            "intrinsicsSource": latestSource,
            "encodeMs": latestEncodeMs,
        ])
    }

    private func emit(_ payload: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
        }
    }
}
