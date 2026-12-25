package io.openbene.openbene_app.zenoh

import org.json.JSONObject
import java.nio.ByteBuffer
import java.nio.ByteOrder

data class FrameMetadata(
    val width: Int = 0,
    val height: Int = 0,
    val depthWidth: Int = 0,
    val depthHeight: Int = 0,
    val fx: Double = 0.0,
    val fy: Double = 0.0,
    val cx: Double = 0.0,
    val cy: Double = 0.0,
    val trackingState: String = "unknown",
    val depthSource: String = "none",
    val confidenceWidth: Int = 0,
    val confidenceHeight: Int = 0,
) {
    fun toJson(): String = JSONObject()
        .put("width", width)
        .put("height", height)
        .put("depthWidth", depthWidth)
        .put("depthHeight", depthHeight)
        .put("fx", fx)
        .put("fy", fy)
        .put("cx", cx)
        .put("cy", cy)
        .put("trackingState", trackingState)
        .put("depthSource", depthSource)
        .put("confidenceWidth", confidenceWidth)
        .put("confidenceHeight", confidenceHeight)
        .toString()
}

data class CaptureFrame(
    val frameId: Long,
    val timestampNs: Long,
    val rgbJpeg: ByteArray? = null,
    val depthPng: ByteArray? = null,
    val confidencePng: ByteArray? = null,
    val pose: FloatArray? = null,
    val metadata: FrameMetadata = FrameMetadata(),
)

object FrameCodec {
    const val PACKET_MAGIC = 0x444B505A // "ZPKD" little-endian
    const val PACKET_HEADER_BYTES = 24
    const val SECTION_RGB_JPEG = 1
    const val SECTION_DEPTH_PNG = 2
    const val SECTION_CONFIDENCE_PNG = 3
    const val SECTION_POSE = 4
    const val SECTION_METADATA = 5

    fun flagsFor(frame: CaptureFrame): Int {
        var flags = 0
        if (frame.rgbJpeg != null) flags = flags or (1 shl 0)
        if (frame.depthPng != null) flags = flags or (1 shl 1)
        if (frame.confidencePng != null) flags = flags or (1 shl 2)
        if (frame.pose?.size == 16) flags = flags or (1 shl 3)
        return flags
    }

    fun encode(frame: CaptureFrame): ByteArray {
        val sections = ArrayList<Pair<Int, ByteArray>>(5)
        frame.rgbJpeg?.let { sections.add(SECTION_RGB_JPEG to it) }
        frame.depthPng?.let { sections.add(SECTION_DEPTH_PNG to it) }
        frame.confidencePng?.let { sections.add(SECTION_CONFIDENCE_PNG to it) }
        frame.pose?.takeIf { it.size == 16 }?.let { pose ->
            val payload = ByteBuffer.allocate(pose.size * 4).order(ByteOrder.LITTLE_ENDIAN)
            pose.forEach { payload.putFloat(it) }
            sections.add(SECTION_POSE to payload.array())
        }
        sections.add(SECTION_METADATA to frame.metadata.toJson().toByteArray(Charsets.UTF_8))

        val total = PACKET_HEADER_BYTES + sections.sumOf { it.second.size + 8 }
        val buffer = ByteBuffer.allocate(total).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(PACKET_MAGIC)
        buffer.putShort(Protocol.VERSION.toShort())
        buffer.putShort(flagsFor(frame).toShort())
        buffer.putLong(frame.timestampNs)
        buffer.putInt(frame.frameId.toInt())
        buffer.putInt(sections.size)
        sections.forEach { (type, payload) ->
            buffer.putInt(type)
            buffer.putInt(payload.size)
            buffer.put(payload)
        }
        return buffer.array()
    }
}
