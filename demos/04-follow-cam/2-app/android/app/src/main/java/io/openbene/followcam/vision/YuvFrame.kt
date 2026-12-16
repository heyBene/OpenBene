package io.openbene.followcam.vision

/** Copied YUV_420_888 planes; safe to hand to a background detector. */
class YuvFrame(
    val y: ByteArray,
    val u: ByteArray,
    val v: ByteArray,
    val width: Int,
    val height: Int,
    val yRowStride: Int,
    val uRowStride: Int,
    val uPixelStride: Int,
    val vRowStride: Int,
    val vPixelStride: Int,
    val rotationDegrees: Int,
    val timestampS: Double,
) {
    val uprightWidth: Int
        get() = if (rotationDegrees == 90 || rotationDegrees == 270) height else width
    val uprightHeight: Int
        get() = if (rotationDegrees == 90 || rotationDegrees == 270) width else height
}
