import CoreMotion
import Foundation

struct CaptureSettings: Equatable {
    var width: Double = 1280
    var height: Double = 720
    var fps: Double = 15
    var includeRGB = true
    var includeDepth = true
    var includeConfidence = true
    var includePose = true
    var includeIMU = true
    var includeBattery = true
    var legacyVideo = false
    var useSynthetic = false

    var frameInterval: TimeInterval { 1.0 / max(1, min(30, fps)) }
}

final class MotionSampler {
    private let motion = CMMotionManager()
    private let queue = OperationQueue()
    private var running = false
    var onSample: ((Vector3Sample?, Vector3Sample?) -> Void)?

    func start(hertz: Double = 50) {
        guard !running, motion.isDeviceMotionAvailable else { return }
        running = true
        queue.qualityOfService = .userInitiated
        motion.deviceMotionUpdateInterval = 1.0 / hertz
        motion.startDeviceMotionUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let acceleration = Vector3Sample(
                x: data.userAcceleration.x,
                y: data.userAcceleration.y,
                z: data.userAcceleration.z
            )
            let rotation = Vector3Sample(
                x: data.rotationRate.x,
                y: data.rotationRate.y,
                z: data.rotationRate.z
            )
            self.onSample?(acceleration, rotation)
        }
    }

    func stop() {
        guard running else { return }
        running = false
        motion.stopDeviceMotionUpdates()
    }
}
