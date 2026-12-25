import CoreVideo
import Foundation

struct NormalizedCameraIntrinsics {
    let fx: Double
    let fy: Double
    let cx: Double
    let cy: Double
}

struct NativePersonBox {
    let centreX: Double
    let centreY: Double
    let width: Double
    let height: Double
}

struct NativeRigidTransform {
    let x: Double
    let y: Double
    let z: Double
    let rotation: [Double]

    init(columnMajor4x4 m: [Double]) {
        x = m[12]
        y = m[13]
        z = m[14]
        rotation = [m[0], m[4], m[8], m[1], m[5], m[9], m[2], m[6], m[10]]
    }

    func rotate(_ v: [Double]) -> [Double] {
        [
            rotation[0] * v[0] + rotation[1] * v[1] + rotation[2] * v[2],
            rotation[3] * v[0] + rotation[4] * v[1] + rotation[5] * v[2],
            rotation[6] * v[0] + rotation[7] * v[1] + rotation[8] * v[2],
        ]
    }
}

struct NativePlanarPose {
    let x: Double
    let y: Double
    let yawRad: Double
}

enum NativeMarkerGeometry {
    static func wrapRad(_ angleRad: Double) -> Double {
        let twoPi = 2.0 * Double.pi
        var wrapped = angleRad.truncatingRemainder(dividingBy: twoPi)
        if wrapped <= -Double.pi { wrapped += twoPi }
        if wrapped > Double.pi { wrapped -= twoPi }
        return wrapped
    }

    static func deviceInAr(cameraPose: NativeRigidTransform) -> NativePlanarPose {
        let forward = cameraPose.rotate([0, 0, -1])
        let horizontal = hypot(forward[0], forward[2])
        let yaw = horizontal < 1e-6 ? 0.0 : atan2(-forward[2], forward[0])
        return NativePlanarPose(x: cameraPose.x, y: -cameraPose.z, yawRad: wrapRad(yaw))
    }

    static func markerInAr(fromImageAnchor anchor: NativeRigidTransform) -> NativePlanarPose {
        let arrow = anchor.rotate([0, 0, -1])
        let horizontal = hypot(arrow[0], arrow[2])
        let yaw = horizontal < 1e-6 ? 0.0 : atan2(-arrow[2], arrow[0])
        return NativePlanarPose(x: anchor.x, y: -anchor.z, yawRad: wrapRad(yaw))
    }
}

/// Gravity-aligned horizontal LiDAR range estimator, ported from OpenBotNavKit.
enum PersonRangeEstimator {
    static func horizontalDistance(
        depthM: Double,
        u: Double,
        v: Double,
        intrinsics k: NormalizedCameraIntrinsics,
        cameraInAr: NativeRigidTransform
    ) -> Double? {
        guard [depthM, u, v, k.fx, k.fy, k.cx, k.cy].allSatisfy({ $0.isFinite }),
              depthM >= 0.1, depthM <= 8.0, k.fx > 0, k.fy > 0 else { return nil }
        let ray = [(u - k.cx) / k.fx * depthM, -(v - k.cy) / k.fy * depthM, -depthM]
        let world = cameraInAr.rotate(ray)
        let distance = hypot(world[0], world[2])
        return distance.isFinite && distance >= 0.05 ? distance : nil
    }

    static func robustDistance(_ samples: [Double], attempted: Int) -> Double? {
        let values = samples.filter { $0.isFinite && (0.05...8.0).contains($0) }.sorted()
        guard values.count >= 12, attempted > 0, Double(values.count) / Double(attempted) >= 0.4 else {
            return nil
        }
        let median = values[values.count / 2]
        let spread = values[values.count * 3 / 4] - values[values.count / 4]
        guard spread <= max(0.25, median * 0.20) else { return nil }
        return median
    }
}

/// 9x9 central body patch sampler over native ARKit sceneDepth Float32 buffer.
enum PersonDepthSampler {
    static func distance(
        depthMap: CVPixelBuffer,
        confidenceMap: CVPixelBuffer?,
        nativeBox: NativePersonBox,
        intrinsics: NormalizedCameraIntrinsics,
        cameraInAr: NativeRigidTransform
    ) -> Double? {
        guard CVPixelBufferGetPixelFormatType(depthMap) == kCVPixelFormatType_DepthFloat32,
              let confidence = confidenceMap,
              CVPixelBufferGetPixelFormatType(confidence) == kCVPixelFormatType_OneComponent8 else {
            return nil
        }
        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        guard width > 0, height > 0,
              CVPixelBufferGetWidth(confidence) == width,
              CVPixelBufferGetHeight(confidence) == height,
              CVPixelBufferLockBaseAddress(depthMap, .readOnly) == kCVReturnSuccess else {
            return nil
        }
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }
        guard CVPixelBufferLockBaseAddress(confidence, .readOnly) == kCVReturnSuccess else {
            return nil
        }
        defer { CVPixelBufferUnlockBaseAddress(confidence, .readOnly) }
        guard let depthBase = CVPixelBufferGetBaseAddress(depthMap),
              let confidenceBase = CVPixelBufferGetBaseAddress(confidence) else {
            return nil
        }
        let depthStride = CVPixelBufferGetBytesPerRow(depthMap)
        let confidenceStride = CVPixelBufferGetBytesPerRow(confidence)

        var samples: [Double] = []
        var visited = Set<Int>()
        for row in 0..<9 {
            for column in 0..<9 {
                let u = nativeBox.centreX + (Double(column) / 8.0 - 0.5) * nativeBox.width * 0.4
                let v = nativeBox.centreY + (Double(row) / 8.0 * 0.4 - 0.25) * nativeBox.height
                guard (0..<1).contains(u), (0..<1).contains(v) else { continue }
                let x = min(width - 1, Int(u * Double(width)))
                let y = min(height - 1, Int(v * Double(height)))
                guard visited.insert(y * width + x).inserted else { continue }
                let level = confidenceBase.advanced(by: y * confidenceStride)
                    .assumingMemoryBound(to: UInt8.self)[x]
                guard level >= 1 else { continue }
                let z = Double(
                    depthBase.advanced(by: y * depthStride)
                        .assumingMemoryBound(to: Float.self)[x]
                )
                if let value = PersonRangeEstimator.horizontalDistance(
                    depthM: z,
                    u: (Double(x) + 0.5) / Double(width),
                    v: (Double(y) + 0.5) / Double(height),
                    intrinsics: intrinsics,
                    cameraInAr: cameraInAr
                ) {
                    samples.append(value)
                }
            }
        }
        return PersonRangeEstimator.robustDistance(samples, attempted: visited.count)
    }
}
