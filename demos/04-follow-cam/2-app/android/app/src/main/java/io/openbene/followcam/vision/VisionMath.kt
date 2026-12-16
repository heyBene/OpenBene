package io.openbene.followcam.vision

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

data class BoxF(val x1: Float, val y1: Float, val x2: Float, val y2: Float) {
    val width: Float get() = x2 - x1
    val height: Float get() = y2 - y1
    val centreX: Float get() = (x1 + x2) / 2f
    val centreY: Float get() = (y1 + y2) / 2f
}

/** Geometry of a letterboxed model input. All values are in input pixels. */
data class Letterbox(
    val inputSize: Int,
    val scale: Float,
    val scaledWidth: Float,
    val scaledHeight: Float,
    val padX: Float,
    val padY: Float,
    val uprightWidth: Int,
    val uprightHeight: Int,
)

data class PreviewLayout(val width: Int, val height: Int)

object VisionMath {
    /** Camera buffer rotation that makes the image upright on screen. */
    fun rotationDegrees(sensorOrientation: Int, displayRotationDegrees: Int): Int =
        ((sensorOrientation - displayRotationDegrees) % 360 + 360) % 360

    fun letterbox(rawWidth: Int, rawHeight: Int, rotation: Int, inputSize: Int = 300): Letterbox {
        val normalisedRotation = ((rotation % 360) + 360) % 360
        val uprightWidth = if (normalisedRotation == 90 || normalisedRotation == 270) rawHeight else rawWidth
        val uprightHeight = if (normalisedRotation == 90 || normalisedRotation == 270) rawWidth else rawHeight
        val scale = min(inputSize.toFloat() / uprightWidth, inputSize.toFloat() / uprightHeight)
        val scaledWidth = uprightWidth * scale
        val scaledHeight = uprightHeight * scale
        return Letterbox(
            inputSize = inputSize,
            scale = scale,
            scaledWidth = scaledWidth,
            scaledHeight = scaledHeight,
            padX = (inputSize - scaledWidth) / 2f,
            padY = (inputSize - scaledHeight) / 2f,
            uprightWidth = uprightWidth,
            uprightHeight = uprightHeight,
        )
    }

    /** Model box (0..1 over the padded input) to 0..1 over the upright frame. */
    fun modelBoxToFrame(box: BoxF, letterbox: Letterbox): BoxF? {
        val size = letterbox.inputSize.toFloat()
        val x1 = (box.x1 * size - letterbox.padX) / letterbox.scaledWidth
        val x2 = (box.x2 * size - letterbox.padX) / letterbox.scaledWidth
        val y1 = (box.y1 * size - letterbox.padY) / letterbox.scaledHeight
        val y2 = (box.y2 * size - letterbox.padY) / letterbox.scaledHeight
        if (!x1.isFinite() || !x2.isFinite() || !y1.isFinite() || !y2.isFinite()) return null
        val cx1 = max(0f, min(1f, x1))
        val cx2 = max(0f, min(1f, x2))
        val cy1 = max(0f, min(1f, y1))
        val cy2 = max(0f, min(1f, y2))
        if (cx2 - cx1 <= 0f || cy2 - cy1 <= 0f) return null
        return BoxF(cx1, cy1, cx2, cy2)
    }

    /**
     * Centre crop from the full frame to what the full-screen preview shows,
     * then express the box relative to that visible rectangle. Mirrors the
     * ARKit display transform used by the iOS app.
     */
    fun visibleBox(box: BoxF, frameAspect: Float, viewAspect: Float): BoxF? {
        if (!frameAspect.isFinite() || !viewAspect.isFinite() || frameAspect <= 0f || viewAspect <= 0f) return null
        var vx0 = 0f
        var vx1 = 1f
        var vy0 = 0f
        var vy1 = 1f
        if (viewAspect > frameAspect) {
            val visibleWidth = frameAspect / viewAspect
            vx0 = (1f - visibleWidth) / 2f
            vx1 = 1f - vx0
        } else {
            val visibleHeight = viewAspect / frameAspect
            vy0 = (1f - visibleHeight) / 2f
            vy1 = 1f - vy0
        }
        val x1 = max(box.x1, vx0)
        val x2 = min(box.x2, vx1)
        val y1 = max(box.y1, vy0)
        val y2 = min(box.y2, vy1)
        if (x2 <= x1 || y2 <= y1) return null
        return BoxF(
            x1 = (x1 - vx0) / (vx1 - vx0),
            y1 = (y1 - vy0) / (vy1 - vy0),
            x2 = (x2 - vx0) / (vx1 - vx0),
            y2 = (y2 - vy0) / (vy1 - vy0),
        )
    }

    /** The same crop window, useful for preview mapping tests. */
    fun visibleRect(frameAspect: Float, viewAspect: Float): BoxF {
        if (viewAspect > frameAspect) {
            val width = frameAspect / viewAspect
            val x0 = (1f - width) / 2f
            return BoxF(x0, 0f, 1f - x0, 1f)
        }
        val height = viewAspect / frameAspect
        val y0 = (1f - height) / 2f
        return BoxF(0f, y0, 1f, 1f - y0)
    }

    fun rotationSwapsAxes(rotation: Int): Boolean {
        val normalised = ((rotation % 360) + 360) % 360
        return abs(normalised - 90) < 1 || abs(normalised - 270) < 1
    }

    /**
     * View size that keeps the camera buffer's aspect while covering the
     * screen; the parent clips the overflow. For a 2800x1280 screen and a
     * 1280x720 buffer this returns 2800x1575, i.e. no stretching.
     */
    fun previewLayout(
        parentWidth: Int,
        parentHeight: Int,
        previewWidth: Int,
        previewHeight: Int,
        rotation: Int,
    ): PreviewLayout {
        val displayWidth = if (rotationSwapsAxes(rotation)) previewHeight else previewWidth
        val displayHeight = if (rotationSwapsAxes(rotation)) previewWidth else previewHeight
        val scale = max(
            parentWidth.toFloat() / displayWidth,
            parentHeight.toFloat() / displayHeight,
        )
        return PreviewLayout(
            width = (displayWidth * scale).roundToInt(),
            height = (displayHeight * scale).roundToInt(),
        )
    }
}
