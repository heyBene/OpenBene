import ARKit
import Combine
import CoreVideo
import Foundation
import OpenBotNavKit
import SceneKit
import UIKit
import Vision

/// Owns the AR camera, the YOLO detector, the BLE link and the follow executor.
/// Nothing here draws a box or a HUD: the view only shows the camera feed and,
/// on demand, a control strip.
final class FollowSession: NSObject, ObservableObject {
    let sceneView = ARSCNView(frame: .zero)

    @Published private(set) var statusText = ""
    @Published private(set) var connected = false
    @Published private(set) var following = false
    @Published private(set) var pending = false
    @Published private(set) var countdown: Int?
    @Published private(set) var robotName = "未连接"
    @Published private(set) var depthSupported = false
    @Published private(set) var modelText = YoloDetector.modelName
    @Published var controlsVisible = false
    @Published var settings = FollowCamSettings.load()

    private let link = RobotBle()
    private let detector = YoloDetector()
    private lazy var executor = FollowExecutor(link: link, pwm: settings.pwm)
    private let workQueue = DispatchQueue(label: "com.openbene.followcam.detect", qos: .userInitiated)

    private var configuration: ARWorldTrackingConfiguration?
    private var ticker: Timer?
    private var hideTimer: Timer?
    private var started = false
    private var busy = false
    private var lastScan: TimeInterval = -1
    private var lastScanWall: TimeInterval = 0
    private var frameTime: TimeInterval = 0
    private var frameWallTime: TimeInterval = -1
    private var trackingNormal = false

    override init() {
        super.init()
        sceneView.session.delegate = self
        sceneView.session.delegateQueue = .main
        sceneView.automaticallyUpdatesLighting = false
        sceneView.antialiasingMode = .none
        sceneView.scene = SCNScene()
        link.onStateChange = { [weak self] in self?.publish() }
    }

    deinit {
        ticker?.invalidate()
        hideTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - lifecycle

    func prepare() {
        guard !started else {
            resume()
            return
        }
        started = true
        guard ARWorldTrackingConfiguration.isSupported else {
            statusText = "此设备不支持 ARKit，请换一台 iPhone。"
            return
        }
        depthSupported = ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        runSession()
        startTicker()
        link.connectOrScan()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    private func runSession() {
        let configuration = ARWorldTrackingConfiguration()
        configuration.worldAlignment = .gravity
        configuration.planeDetection = []
        if depthSupported { configuration.frameSemantics.insert(.sceneDepth) }
        self.configuration = configuration
        sceneView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    private func resume() {
        guard let configuration else { return }
        sceneView.session.run(configuration, options: [])
    }

    @objc private func appWillResignActive() {
        stopFollowing(reason: "App 切到后台，已停车。")
        sceneView.session.pause()
    }

    @objc private func appDidBecomeActive() {
        resume()
    }

    func stopAll() {
        executor.stop(reason: "已停车。")
        link.stop()
        sceneView.session.pause()
    }

    // MARK: - controls

    func toggleControls() {
        controlsVisible.toggle()
        scheduleHide()
    }

    func showControls() {
        controlsVisible = true
        scheduleHide()
    }

    private func scheduleHide() {
        hideTimer?.invalidate()
        guard controlsVisible else { return }
        hideTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { [weak self] _ in
            self?.controlsVisible = false
        }
    }

    func setTarget(_ target: TargetClass) {
        guard settings.target != target else { return }
        executor.stop(reason: "目标已切换，请重新开始。")
        settings.target = target
        applySettings()
        showControls()
    }

    func applySettings() {
        settings.save()
        executor.applyPwm(settings.pwm)
        executor.applyOptions(options())
        publish()
    }

    func reconnect() {
        link.reconnect()
        publish()
    }

    private func options() -> FollowTestOptions {
        var options = FollowTestOptions()
        options.stopWhenNear = depthSupported
        options.stopDistanceM = settings.stopDistanceM
        options.pauseBeforeReversal = true
        return options
    }

    // MARK: - following

    func startFollowing() {
        guard connected else {
            statusText = "先连接底盘。"
            showControls()
            return
        }
        executor.applyPwm(settings.pwm)
        executor.applyOptions(options())
        executor.requestStart(nowS: predictedNow, delayS: 3)
        publish()
    }

    func stopFollowing(reason: String = "已停车。") {
        executor.stop(reason: reason)
        link.stop()
        statusText = reason
        publish()
    }

    // MARK: - ticking

    private func startTicker() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private var predictedNow: TimeInterval {
        frameTime + max(0, ProcessInfo.processInfo.systemUptime - frameWallTime)
    }

    private func tick() {
        guard started else { return }
        // A stuck inference must not freeze the loop that keeps sending stop
        // frames; release the one-in-flight slot after a second.
        if busy, ProcessInfo.processInfo.systemUptime - lastScanWall > 1.0 { busy = false }
        let fresh = frameWallTime > 0 && ProcessInfo.processInfo.systemUptime - frameWallTime <= 0.5
        executor.tick(
            nowS: predictedNow,
            trackingNormal: trackingNormal && fresh,
            linkAvailable: link.telemetry.connected
        )
        publish()
    }

    private func publish() {
        if connected != link.telemetry.connected { connected = link.telemetry.connected }
        if robotName != link.robotName { robotName = link.robotName }
        if following != executor.active { following = executor.active }
        let isPending = executor.pending != nil
        if pending != isPending { pending = isPending }
        if isPending, let deadline = executor.deadlineS {
            countdown = max(0, Int(ceil(deadline - predictedNow)))
        } else if countdown != nil {
            countdown = nil
        }
        if executor.active || isPending, statusText != executor.status {
            statusText = executor.status
        }
    }

    // MARK: - frames

    private func interfaceOrientation() -> UIInterfaceOrientation {
        sceneView.window?.windowScene?.interfaceOrientation ?? .landscapeRight
    }

    private func visionOrientation(_ orientation: UIInterfaceOrientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .landscapeRight: return .up
        case .landscapeLeft: return .down
        case .portrait: return .right
        case .portraitUpsideDown: return .left
        default: return .up
        }
    }

    /// Vision returns the box in the oriented image; the follow maths wants the
    /// same box in the sensor's native image, because ARKit's display transform
    /// is defined there.
    private static func nativeBox(_ box: CGRect, vision: CGImagePropertyOrientation) -> PersonBox? {
        let topLeft = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        let native: CGRect
        switch vision {
        case .down:
            native = CGRect(x: 1 - topLeft.maxX, y: 1 - topLeft.maxY, width: topLeft.width, height: topLeft.height)
        default:
            native = topLeft
        }
        guard native.width > 0, native.height > 0, native.isNull == false else { return nil }
        return PersonBox(
            centreX: Double(native.midX),
            centreY: Double(native.midY),
            width: Double(native.width),
            height: Double(native.height)
        )
    }

    private static func depthDistance(
        depth: CVPixelBuffer,
        confidence: CVPixelBuffer,
        box: PersonBox,
        intrinsics: NormalizedCameraIntrinsics,
        camera: RigidTransform
    ) -> Double? {
        guard CVPixelBufferGetPixelFormatType(depth) == kCVPixelFormatType_DepthFloat32,
              CVPixelBufferGetPixelFormatType(confidence) == kCVPixelFormatType_OneComponent8 else { return nil }
        let width = CVPixelBufferGetWidth(depth)
        let height = CVPixelBufferGetHeight(depth)
        guard width > 0, height > 0,
              CVPixelBufferGetWidth(confidence) == width,
              CVPixelBufferGetHeight(confidence) == height,
              CVPixelBufferLockBaseAddress(depth, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(depth, .readOnly) }
        guard CVPixelBufferLockBaseAddress(confidence, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(confidence, .readOnly) }
        guard let depthBase = CVPixelBufferGetBaseAddress(depth),
              let confidenceBase = CVPixelBufferGetBaseAddress(confidence) else { return nil }
        let depthStride = CVPixelBufferGetBytesPerRow(depth)
        let confidenceStride = CVPixelBufferGetBytesPerRow(confidence)

        var samples: [Double] = []
        for row in 0..<5 {
            for column in 0..<5 {
                let u = box.centreX + (Double(column) / 4 - 0.5) * box.width * 0.4
                let v = box.centreY + (Double(row) / 4 * 0.4 - 0.2) * box.height
                guard u > 0, u < 1, v > 0, v < 1 else { continue }
                let x = min(width - 1, Int(u * Double(width)))
                let y = min(height - 1, Int(v * Double(height)))
                let level = confidenceBase.advanced(by: y * confidenceStride)
                    .assumingMemoryBound(to: UInt8.self)[x]
                guard level >= 1 else { continue }
                let z = Double(
                    depthBase.advanced(by: y * depthStride)
                        .assumingMemoryBound(to: Float.self)[x]
                )
                if let distance = PersonRangeEstimator.horizontalDistance(
                    depthM: z,
                    u: (Double(x) + 0.5) / Double(width),
                    v: (Double(y) + 0.5) / Double(height),
                    intrinsics: intrinsics,
                    cameraInAr: camera
                ) {
                    samples.append(distance)
                }
            }
        }
        let values = samples.filter { $0.isFinite && (0.05...8).contains($0) }.sorted()
        guard values.count >= 6 else { return nil }
        return values[values.count / 2]
    }

    private func finish(_ detections: [PersonDetection], error: String?, timestamp: TimeInterval) {
        busy = false
        if let error { statusText = "检测失败：" + error }
        executor.observeDetections(detections, timestampS: timestamp)
        publish()
    }
}

extension FollowSession: ARSessionDelegate {
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        frameTime = frame.timestamp
        frameWallTime = ProcessInfo.processInfo.systemUptime
        trackingNormal = frame.camera.trackingState == .normal

        guard !busy, frame.timestamp - lastScan >= (1.0 / 15.0) else { return }
        let viewport = sceneView.bounds.size
        guard viewport.width > 0, viewport.height > 0 else { return }
        busy = true
        lastScan = frame.timestamp
        lastScanWall = ProcessInfo.processInfo.systemUptime

        let orientation = interfaceOrientation()
        let vision = visionOrientation(orientation)
        let displayTransform = frame.displayTransform(for: orientation, viewportSize: viewport)

        let image = frame.capturedImage
        let depth = frame.sceneDepth?.depthMap
        let confidence = frame.sceneDepth?.confidenceMap
        let matrix = frame.camera.intrinsics
        let resolution = frame.camera.imageResolution
        let intrinsics = NormalizedCameraIntrinsics(
            fx: Double(matrix.columns.0.x) / Double(resolution.width),
            fy: Double(matrix.columns.1.y) / Double(resolution.height),
            cx: Double(matrix.columns.2.x) / Double(resolution.width),
            cy: Double(matrix.columns.2.y) / Double(resolution.height)
        )
        let pose = frame.camera.transform
        let camera = RigidTransform(columnMajor4x4: [pose.columns.0, pose.columns.1, pose.columns.2, pose.columns.3]
            .flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] })

        let settings = self.settings
        let detector = self.detector
        workQueue.async { [weak self] in
            var detections: [PersonDetection] = []
            var failure: String?
            do {
                let objects = try detector.detect(image, orientation: vision, target: settings.target)
                for object in objects {
                    guard let labelled = object.labels.first,
                          Double(labelled.confidence) >= settings.confidence,
                          let native = Self.nativeBox(object.boundingBox, vision: vision) else { continue }
                    let visible = native.cgRect.applying(displayTransform)
                        .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
                    guard !visible.isNull, visible.width > 0.02, visible.height > 0.02 else { continue }
                    var box = PersonBox(
                        centreX: Double(visible.midX),
                        centreY: Double(visible.midY),
                        width: Double(visible.width),
                        height: Double(visible.height)
                    )
                    if settings.mirrorSteering {
                        box = PersonBox(centreX: 1 - box.centreX, centreY: box.centreY, width: box.width, height: box.height)
                    }
                    var distance: Double?
                    if let depth, let confidence {
                        distance = Self.depthDistance(
                            depth: depth,
                            confidence: confidence,
                            box: native,
                            intrinsics: intrinsics,
                            camera: camera
                        )
                    }
                    detections.append(PersonDetection(box: box, confidence: Double(labelled.confidence), distanceM: distance))
                }
            } catch {
                failure = error.localizedDescription
            }
            DispatchQueue.main.async {
                self?.finish(detections, error: failure, timestamp: frame.timestamp)
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        statusText = "AR 会话失败：" + error.localizedDescription
        stopFollowing(reason: "AR 会话失败，已停车。")
    }

    func sessionWasInterrupted(_ session: ARSession) {
        stopFollowing(reason: "相机中断，已停车。")
    }
}

private extension PersonBox {
    var cgRect: CGRect {
        CGRect(
            x: centreX - width / 2,
            y: centreY - height / 2,
            width: width,
            height: height
        )
    }
}
