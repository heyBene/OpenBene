package io.openbene.openbene_app.vision

import com.google.ar.core.Pose
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin
import kotlin.math.sqrt

data class PlanarPose(val x: Double, val y: Double, val yawRad: Double) {
    companion object {
        fun wrapRad(angleRad: Double): Double {
            var wrapped = angleRad % (2.0 * Math.PI)
            if (wrapped <= -Math.PI) wrapped += 2.0 * Math.PI
            if (wrapped > Math.PI) wrapped -= 2.0 * Math.PI
            return wrapped
        }
    }
}

data class ArCameraIntrinsics(
    val fx: Double,
    val fy: Double,
    val cx: Double,
    val cy: Double,
    val width: Int,
    val height: Int,
) {
    companion object {
        fun fromHorizontalFov(width: Int, height: Int, hfovDeg: Double = 60.0): ArCameraIntrinsics {
            val focal = 0.5 * width / kotlin.math.tan(Math.toRadians(hfovDeg) * 0.5)
            return ArCameraIntrinsics(focal, focal, 0.5 * width, 0.5 * height, width, height)
        }
    }
}

class RigidTransform(val x: Double, val y: Double, val z: Double, val rotation: DoubleArray) {
    fun rotate(vector: DoubleArray): DoubleArray {
        val r = rotation
        return doubleArrayOf(
            r[0] * vector[0] + r[1] * vector[1] + r[2] * vector[2],
            r[3] * vector[0] + r[4] * vector[1] + r[5] * vector[2],
            r[6] * vector[0] + r[7] * vector[1] + r[8] * vector[2],
        )
    }

    companion object {
        fun fromPose(pose: Pose): RigidTransform {
            val t = pose.translation
            val q = pose.rotationQuaternion
            return RigidTransform(t[0].toDouble(), t[1].toDouble(), t[2].toDouble(), rotationFromQuaternion(q))
        }

        fun rotationFromQuaternion(q: FloatArray): DoubleArray {
            val x = q[0].toDouble()
            val y = q[1].toDouble()
            val z = q[2].toDouble()
            val w = q[3].toDouble()
            return doubleArrayOf(
                1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w),
                2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w),
                2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y),
            )
        }
    }
}

object MarkerGeometry {
    const val DEFAULT_CODE_QUAD_SIZE_M = 0.12
    const val DEFAULT_CAMERA_HEIGHT_M = 0.40
    const val CODE_CENTRE_OFFSET_ALONG_Y_M = -0.0033
    const val YAW_GATE_DEG = 60.0

    fun pixelRay(intrinsics: ArCameraIntrinsics, u: Double, v: Double): DoubleArray {
        val dx = (u - intrinsics.cx) / intrinsics.fx
        val dy = -(v - intrinsics.cy) / intrinsics.fy
        val length = sqrt(dx * dx + dy * dy + 1.0)
        return doubleArrayOf(dx / length, dy / length, -1.0 / length)
    }

    fun intersectFloor(origin: DoubleArray, direction: DoubleArray, floorY: Double): DoubleArray? {
        if (direction[1] > -1e-3) return null
        val distance = (floorY - origin[1]) / direction[1]
        if (distance <= 0.0) return null
        return doubleArrayOf(
            origin[0] + distance * direction[0],
            origin[1] + distance * direction[1],
            origin[2] + distance * direction[2],
        )
    }

    fun quadOnFloor(
        corners: List<DoubleArray>,
        intrinsics: ArCameraIntrinsics,
        cameraPose: RigidTransform,
        floorY: Double,
    ): List<DoubleArray>? {
        val origin = doubleArrayOf(cameraPose.x, cameraPose.y, cameraPose.z)
        val quad = ArrayList<DoubleArray>(corners.size)
        for (corner in corners) {
            val ray = cameraPose.rotate(pixelRay(intrinsics, corner[0], corner[1]))
            val hit = intersectFloor(origin, ray, floorY) ?: return null
            quad.add(hit)
        }
        return quad
    }

    fun meanEdgeLength(quad: List<DoubleArray>): Double {
        if (quad.size < 2) return 0.0
        var total = 0.0
        for (index in quad.indices) {
            val a = quad[index]
            val b = quad[(index + 1) % quad.size]
            total += sqrt((a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]) + (a[2] - b[2]) * (a[2] - b[2]))
        }
        return total / quad.size
    }

    fun planarYawOfDirection(direction: DoubleArray): Double = atan2(-direction[2], direction[0])

    fun planarPoseOfPoint(position: DoubleArray, yawRad: Double): PlanarPose =
        PlanarPose(position[0], -position[2], PlanarPose.wrapRad(yawRad))

    fun deviceInAr(cameraPose: RigidTransform): PlanarPose {
        val forward = cameraPose.rotate(doubleArrayOf(0.0, 0.0, -1.0))
        val horizontal = hypot(forward[0], forward[2])
        val yaw = if (horizontal < 1e-6) 0.0 else planarYawOfDirection(doubleArrayOf(forward[0], 0.0, forward[2]))
        return planarPoseOfPoint(doubleArrayOf(cameraPose.x, cameraPose.y, cameraPose.z), yaw)
    }

    fun markerInArFromImagePose(imagePose: RigidTransform): PlanarPose {
        val arrow = imagePose.rotate(doubleArrayOf(0.0, 0.0, -1.0))
        val horizontal = hypot(arrow[0], arrow[2])
        val yaw = if (horizontal < 1e-6) 0.0 else planarYawOfDirection(doubleArrayOf(arrow[0], 0.0, arrow[2]))
        return planarPoseOfPoint(doubleArrayOf(imagePose.x, imagePose.y, imagePose.z), yaw)
    }

    fun solveCameraHeight(
        corners: List<DoubleArray>,
        intrinsics: ArCameraIntrinsics,
        cameraPose: RigidTransform,
        quadSizeM: Double,
        assumedHeightM: Double = DEFAULT_CAMERA_HEIGHT_M,
        iterations: Int = 3,
    ): Double? {
        var height = assumedHeightM
        repeat(iterations.coerceAtLeast(1)) {
            val quad = quadOnFloor(corners, intrinsics, cameraPose, cameraPose.y - height) ?: return null
            val measured = meanEdgeLength(quad)
            if (measured <= 1e-6) return null
            height *= quadSizeM / measured
            if (height <= 0.02 || height > 3.0) return null
        }
        return height
    }

    fun markerPoseFromQuad(
        corners: List<DoubleArray>,
        intrinsics: ArCameraIntrinsics,
        cameraPose: RigidTransform,
        floorY: Double? = null,
        quadSizeM: Double = DEFAULT_CODE_QUAD_SIZE_M,
        assumedHeightM: Double = DEFAULT_CAMERA_HEIGHT_M,
        centreOffsetAlongYM: Double = CODE_CENTRE_OFFSET_ALONG_Y_M,
        deviceYawRad: Double? = null,
    ): PlanarPose? {
        if (corners.size != 4) return null
        val resolvedFloorY = floorY
            ?: cameraPose.y - (solveCameraHeight(corners, intrinsics, cameraPose, quadSizeM, assumedHeightM)
                ?: assumedHeightM)
        val quad = quadOnFloor(corners, intrinsics, cameraPose, resolvedFloorY) ?: return null
        var cx = 0.0
        var cy = 0.0
        var cz = 0.0
        for (p in quad) {
            cx += p[0] / 4.0
            cy += p[1] / 4.0
            cz += p[2] / 4.0
        }
        val topMidX = (quad[0][0] + quad[1][0]) * 0.5
        val topMidZ = (quad[0][2] + quad[1][2]) * 0.5
        val botMidX = (quad[3][0] + quad[2][0]) * 0.5
        val botMidZ = (quad[3][2] + quad[2][2]) * 0.5
        val upX = topMidX - botMidX
        val upZ = topMidZ - botMidZ
        if (hypot(upX, upZ) < 1e-6) return null
        val quadYaw = planarYawOfDirection(doubleArrayOf(upX, 0.0, upZ))
        val yaw = if (deviceYawRad != null &&
            abs(PlanarPose.wrapRad(quadYaw - deviceYawRad)) > Math.toRadians(YAW_GATE_DEG)
        ) {
            deviceYawRad
        } else {
            quadYaw
        }
        return planarPoseOfPoint(
            doubleArrayOf(cx + centreOffsetAlongYM * cos(yaw), cy, cz - centreOffsetAlongYM * sin(yaw)),
            yaw,
        )
    }
}
