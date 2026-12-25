import ARKit
import CoreVideo
import Flutter
import Foundation
import SceneKit
import UIKit
import Vision

public final class VisionArBridge: NSObject, FlutterStreamHandler {
    public static let methodChannelName = "io.openbene.app/vision/methods"
    public static let eventChannelName = "io.openbene.app/vision/events"
    public static let previewViewType = "io.openbene.app/vision_preview"

    private var eventSink: FlutterEventSink?
    private weak var activeView: VisionPreviewPlatformView?
    private var currentMode = "idle"
    private var targetClass = "person"
    private var mirrorSteering = false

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
        registrar.register(
            VisionPreviewFactory(bridge: self),
            withId: Self.previewViewType
        )
    }

    func bind(view: VisionPreviewPlatformView) {
        activeView?.stopSession()
        activeView = view
        view.applyMode(currentMode, targetClass: targetClass, mirrorSteering: mirrorSteering)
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
        case "getCapabilities":
            result([
                "depthSupported": ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth),
                "arSupported": ARWorldTrackingConfiguration.isSupported,
                "detectorName": "YOLO11n CoreML",
                "platform": "ios",
            ])
        case "setMode":
            currentMode = args["mode"] as? String ?? "idle"
            targetClass = args["targetClass"] as? String ?? targetClass
            mirrorSteering = args["mirrorSteering"] as? Bool ?? mirrorSteering
            activeView?.applyMode(currentMode, targetClass: targetClass, mirrorSteering: mirrorSteering)
            result(nil)
        case "setFollowConfig":
            targetClass = args["targetClass"] as? String ?? targetClass
            mirrorSteering = args["mirrorSteering"] as? Bool ?? mirrorSteering
            activeView?.updateFollowConfig(targetClass: targetClass, mirrorSteering: mirrorSteering)
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    func emit(_ payload: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
        }
    }
}

final class VisionPreviewFactory: NSObject, FlutterPlatformViewFactory {
    private let bridge: VisionArBridge

    init(bridge: VisionArBridge) {
        self.bridge = bridge
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        VisionPreviewPlatformView(frame: frame, bridge: bridge)
    }
}

final class VisionPreviewPlatformView: NSObject, FlutterPlatformView, ARSessionDelegate {
    private let sceneView: ARSCNView
    private let bridge: VisionArBridge
    private let detector = YoloDetector()
    private let workQueue = DispatchQueue(label: "io.openbene.vision.detect", qos: .userInitiated)

    private var mode = "idle"
    private var targetClass = "person"
    private var mirrorSteering = false
    private var busy = false
    private var lastScanS: TimeInterval = -1
    private var lastPoseEmitS: TimeInterval = -1

    private let markerAssets = [
        ("mk_entrance", "openbene_mk_entrance"),
        ("mk_junction", "openbene_mk_junction"),
        ("mk_room101", "openbene_mk_room101"),
        ("mk_room102", "openbene_mk_room102"),
    ]

    init(frame: CGRect, bridge: VisionArBridge) {
        self.sceneView = ARSCNView(frame: frame)
        self.bridge = bridge
        super.init()
        sceneView.backgroundColor = UIColor(red: 0.06, green: 0.09, blue: 0.13, alpha: 1)
        sceneView.automaticallyUpdatesLighting = false
        sceneView.antialiasingMode = .none
        sceneView.scene = SCNScene()
        sceneView.session.delegate = self
        sceneView.session.delegateQueue = .main
        bridge.bind(view: self)
    }

    func view() -> UIView { sceneView }

    func updateFollowConfig(targetClass: String, mirrorSteering: Bool) {
        self.targetClass = targetClass
        self.mirrorSteering = mirrorSteering
    }

    func applyMode(_ nextMode: String, targetClass: String, mirrorSteering: Bool) {
        self.targetClass = targetClass
        self.mirrorSteering = mirrorSteering
        if mode == nextMode { return }
        stopSession()
        mode = nextMode
        guard nextMode != "idle" else {
            bridge.emit(["event": "status", "message": "相机待机"])
            return
        }
        guard ARWorldTrackingConfiguration.isSupported else {
            bridge.emit(["event": "error", "message": "此设备不支持 ARKit"])
            return
        }

        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = .gravity
        if nextMode == "follow", ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth)
        } else if nextMode == "navigate" {
            let images = loadReferenceImages()
            if !images.isEmpty {
                config.detectionImages = images
                config.maximumNumberOfTrackedImages = 1
            }
        }
        sceneView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        bridge.emit(["event": "status", "message": "ARKit \(nextMode) 已启动"])
    }

    func stopSession() {
        sceneView.session.pause()
        busy = false
        mode = "idle"
    }

    private func loadReferenceImages() -> Set<ARReferenceImage> {
        var result = Set<ARReferenceImage>()
        let bundle = Bundle(for: VisionPreviewPlatformView.self)
        for (markerId, resourceName) in markerAssets {
            guard let url = bundle.url(forResource: resourceName, withExtension: "png")
                ?? Bundle.main.url(forResource: resourceName, withExtension: "png"),
                  let cgImage = UIImage(contentsOfFile: url.path)?.cgImage else { continue }
            let reference = ARReferenceImage(cgImage, orientation: .up, physicalWidth: 0.2)
            reference.name = markerId
            result.insert(reference)
        }
        return result
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let normal: Bool
        if case .normal = frame.camera.trackingState { normal = true } else { normal = false }

        if mode == "follow" {
            handleFollowFrame(frame, trackingNormal: normal)
        } else if mode == "navigate" {
            handleNavigateFrame(frame, trackingNormal: normal)
        }
    }

    private func handleFollowFrame(_ frame: ARFrame, trackingNormal: Bool) {
        guard !busy, frame.timestamp - lastScanS >= (1.0 / 15.0) else { return }
        let viewport = sceneView.bounds.size
        guard viewport.width > 0, viewport.height > 0 else { return }
        busy = true
        lastScanS = frame.timestamp

        let orientation = sceneView.window?.windowScene?.interfaceOrientation ?? .landscapeRight
        let visionOrientation = Self.visionOrientation(for: orientation)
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
        let camera = NativeRigidTransform(
            columnMajor4x4: [pose.columns.0, pose.columns.1, pose.columns.2, pose.columns.3]
                .flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] }
        )
        let desiredTarget = targetClass
        let mirror = mirrorSteering
        let timestamp = frame.timestamp

        workQueue.async { [weak self] in
            let started = ProcessInfo.processInfo.systemUptime
            var items: [[String: Any]] = []
            do {
                let raw = try self?.detector.detect(image, orientation: visionOrientation, targetClass: desiredTarget) ?? []
                for entry in raw {
                    guard let native = Self.nativeRect(from: entry.box, vision: visionOrientation) else { continue }
                    let visible = native.applying(displayTransform).intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
                    guard !visible.isNull, visible.width > 0.02, visible.height > 0.02 else { continue }
                    let cx = mirror ? Double(1 - visible.midX) : Double(visible.midX)
                    var payload: [String: Any] = [
                        "centreX": cx,
                        "centreY": Double(visible.midY),
                        "width": Double(visible.width),
                        "height": Double(visible.height),
                        "confidence": entry.confidence,
                        "className": entry.className,
                    ]
                    if let depth {
                        let nativeBox = NativePersonBox(
                            centreX: Double(native.midX),
                            centreY: Double(native.midY),
                            width: Double(native.width),
                            height: Double(native.height)
                        )
                        if let distanceM = PersonDepthSampler.distance(
                            depthMap: depth,
                            confidenceMap: confidence,
                            nativeBox: nativeBox,
                            intrinsics: intrinsics,
                            cameraInAr: camera
                        ) {
                            payload["distanceM"] = distanceM
                        }
                    }
                    items.append(payload)
                }
            } catch {
                self?.bridge.emit(["event": "error", "message": "检测错误：\(error.localizedDescription)"])
            }
            let ms = (ProcessInfo.processInfo.systemUptime - started) * 1000
            DispatchQueue.main.async {
                self?.busy = false
                self?.bridge.emit([
                    "event": "detections",
                    "timestampS": timestamp,
                    "trackingNormal": trackingNormal,
                    "processingMs": ms,
                    "detectorName": YoloDetector.modelName,
                    "detections": items,
                ])
            }
        }
    }

    private func handleNavigateFrame(_ frame: ARFrame, trackingNormal: Bool) {
        let matrix = frame.camera.transform
        let camera = NativeRigidTransform(
            columnMajor4x4: [matrix.columns.0, matrix.columns.1, matrix.columns.2, matrix.columns.3]
                .flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] }
        )
        let device = NativeMarkerGeometry.deviceInAr(cameraPose: camera)
        var markerPayload: [String: Any]?

        for anchor in frame.anchors {
            guard let imageAnchor = anchor as? ARImageAnchor,
                  imageAnchor.isTracked,
                  let name = imageAnchor.referenceImage.name else { continue }
            let m = imageAnchor.transform
            let rigid = NativeRigidTransform(
                columnMajor4x4: [m.columns.0, m.columns.1, m.columns.2, m.columns.3]
                    .flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] }
            )
            let marker = NativeMarkerGeometry.markerInAr(fromImageAnchor: rigid)
            markerPayload = [
                "markerId": name,
                "markerX": marker.x,
                "markerY": marker.y,
                "markerYawRad": marker.yawRad,
                "fixSource": "ar_image",
            ]
            break
        }

        guard markerPayload != nil || frame.timestamp - lastPoseEmitS >= 0.08 else { return }
        lastPoseEmitS = frame.timestamp
        var event: [String: Any] = [
            "event": "ar_pose",
            "timestampS": frame.timestamp,
            "trackingNormal": trackingNormal,
            "deviceX": device.x,
            "deviceY": device.y,
            "deviceYawRad": device.yawRad,
        ]
        if let markerPayload {
            for (k, v) in markerPayload { event[k] = v }
        }
        bridge.emit(event)
    }

    private static func visionOrientation(for orientation: UIInterfaceOrientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .landscapeRight: return .up
        case .landscapeLeft: return .down
        case .portrait: return .right
        case .portraitUpsideDown: return .left
        default: return .up
        }
    }

    private static func nativeRect(from box: CGRect, vision: CGImagePropertyOrientation) -> CGRect? {
        let topLeft = CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
        let native: CGRect
        switch vision {
        case .down:
            native = CGRect(x: 1 - topLeft.maxX, y: 1 - topLeft.maxY, width: topLeft.width, height: topLeft.height)
        case .right:
            native = CGRect(x: topLeft.minY, y: 1 - topLeft.maxX, width: topLeft.height, height: topLeft.width)
        case .left:
            native = CGRect(x: 1 - topLeft.maxY, y: topLeft.minX, width: topLeft.height, height: topLeft.width)
        default:
            native = topLeft
        }
        guard native.width > 0, native.height > 0, !native.isNull else { return nil }
        return native
    }
}
