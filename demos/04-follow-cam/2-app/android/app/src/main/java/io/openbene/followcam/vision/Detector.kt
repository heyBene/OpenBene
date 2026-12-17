package io.openbene.followcam.vision

import android.content.Context
import org.tensorflow.lite.Interpreter
import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.MappedByteBuffer
import java.nio.channels.FileChannel

data class Detection(val box: BoxF, val score: Float, val classId: Int)

/**
 * Bundled SSD MobileNet v1 (COCO, 300x300, uint8) with the TFLite detection
 * post-process (NMS) built into the graph. Person/dog/cat are class ids 0/17/16.
 */
class Detector(context: Context) : Closeable {
    companion object {
        const val INPUT_SIZE = 300
        private const val MODEL_ASSET = "models/ssd_mobilenet_v1_1_metadata.tflite"
    }

    private val interpreter: Interpreter
    private val inputBuffer = ByteBuffer.allocateDirect(INPUT_SIZE * INPUT_SIZE * 3).order(ByteOrder.nativeOrder())
    private val rgb = ByteArray(INPUT_SIZE * INPUT_SIZE * 3)

    private val locationIndex: Int
    private val categoryIndex: Int
    private val scoreIndex: Int
    private val countIndex: Int
    private val maxDetections: Int

    private val locations: Array<Array<FloatArray>>
    private val categories: Array<FloatArray>
    private val scores: Array<FloatArray>
    private val count = FloatArray(1)

    val modelName: String = "SSD MobileNet 300"

    init {
        interpreter = Interpreter(loadModel(context), Interpreter.Options().apply {
            setNumThreads(4)
            setUseXNNPACK(true)
        })
        locationIndex = outputIndex("location", 0)
        categoryIndex = outputIndex("category", 1)
        scoreIndex = outputIndex("score", 2)
        countIndex = outputIndex("num", 3)
        val locationShape = interpreter.getOutputTensor(locationIndex).shape()
        maxDetections = if (locationShape.size >= 2) locationShape[1] else 10
        locations = Array(1) { Array(maxDetections) { FloatArray(4) } }
        categories = Array(1) { FloatArray(maxDetections) }
        scores = Array(1) { FloatArray(maxDetections) }
    }

    fun detect(frame: YuvFrame): List<Detection> {
        val letterbox = VisionMath.letterbox(frame.width, frame.height, frame.rotationDegrees, INPUT_SIZE)
        fillInput(frame, letterbox)
        return infer(letterbox)
    }

    fun detect(bitmap: android.graphics.Bitmap): List<Detection> {
        val box = VisionMath.letterbox(bitmap.width, bitmap.height, 0, INPUT_SIZE)
        val canvasImage = android.graphics.Bitmap.createBitmap(INPUT_SIZE, INPUT_SIZE, android.graphics.Bitmap.Config.ARGB_8888)
        val left = box.padX.toFloat()
        val top = box.padY.toFloat()
        android.graphics.Canvas(canvasImage).drawBitmap(bitmap, null,
            android.graphics.RectF(left, top, left + box.scaledWidth, top + box.scaledHeight),
            android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG))
        inputBuffer.rewind()
        for (y in 0 until INPUT_SIZE) for (x in 0 until INPUT_SIZE) {
            val pixel = canvasImage.getPixel(x, y)
            inputBuffer.put((pixel shr 16).toByte()).put((pixel shr 8).toByte()).put(pixel.toByte())
        }
        canvasImage.recycle()
        return infer(box)
    }

    private fun infer(letterbox: Letterbox): List<Detection> {
        inputBuffer.rewind()
        interpreter.runForMultipleInputsOutputs(
            arrayOf(inputBuffer),
            mapOf(
                locationIndex to locations,
                categoryIndex to categories,
                scoreIndex to scores,
                countIndex to count,
            ),
        )
        val found = count[0].toInt().coerceIn(0, maxDetections)
        val result = ArrayList<Detection>(found)
        for (i in 0 until found) {
            val score = scores[0][i]
            if (!score.isFinite() || score <= 0f) continue
            val box = locations[0][i]
            val y1 = box[0].coerceIn(0f, 1f)
            val x1 = box[1].coerceIn(0f, 1f)
            val y2 = box[2].coerceIn(0f, 1f)
            val x2 = box[3].coerceIn(0f, 1f)
            if (x2 <= x1 || y2 <= y1) continue
            val frameBox = VisionMath.modelBoxToFrame(BoxF(x1, y1, x2, y2), letterbox) ?: continue
            result.add(Detection(box = frameBox, score = score, classId = categories[0][i].toInt()))
        }
        return result
    }

    private fun fillInput(frame: YuvFrame, letterbox: Letterbox) {
        rgb.fill(0)
        val rotation = ((frame.rotationDegrees % 360) + 360) % 360
        val rawWidth = frame.width
        val rawHeight = frame.height
        val uprightWidth = letterbox.uprightWidth
        val uprightHeight = letterbox.uprightHeight
        for (my in 0 until INPUT_SIZE) {
            val vy = (my + 0.5f - letterbox.padY) / letterbox.scaledHeight
            if (vy < 0f || vy >= 1f) continue
            val sy = (vy * uprightHeight).toInt().coerceIn(0, uprightHeight - 1)
            for (mx in 0 until INPUT_SIZE) {
                val ux = (mx + 0.5f - letterbox.padX) / letterbox.scaledWidth
                if (ux < 0f || ux >= 1f) continue
                val sx = (ux * uprightWidth).toInt().coerceIn(0, uprightWidth - 1)
                val rx: Int
                val ry: Int
                when (rotation) {
                    90 -> {
                        rx = sy
                        ry = rawHeight - 1 - sx
                    }
                    180 -> {
                        rx = rawWidth - 1 - sx
                        ry = rawHeight - 1 - sy
                    }
                    270 -> {
                        rx = rawWidth - 1 - sy
                        ry = sx
                    }
                    else -> {
                        rx = sx
                        ry = sy
                    }
                }
                val yValue = frame.y[ry * frame.yRowStride + rx].toInt() and 0xFF
                val cIndex = (ry / 2) * frame.uRowStride + (rx / 2) * frame.uPixelStride
                val uValue = (frame.u[cIndex].toInt() and 0xFF) - 128
                val vIndex = (ry / 2) * frame.vRowStride + (rx / 2) * frame.vPixelStride
                val vValue = (frame.v[vIndex].toInt() and 0xFF) - 128
                val r = (yValue + 1.402f * vValue).toInt().coerceIn(0, 255)
                val g = (yValue - 0.344136f * uValue - 0.714136f * vValue).toInt().coerceIn(0, 255)
                val b = (yValue + 1.772f * uValue).toInt().coerceIn(0, 255)
                val offset = (my * INPUT_SIZE + mx) * 3
                rgb[offset] = r.toByte()
                rgb[offset + 1] = g.toByte()
                rgb[offset + 2] = b.toByte()
            }
        }
        inputBuffer.rewind()
        inputBuffer.put(rgb)
        inputBuffer.rewind()
    }

    private fun outputIndex(namePart: String, fallback: Int): Int {
        for (i in 0 until interpreter.outputTensorCount) {
            if (interpreter.getOutputTensor(i).name().contains(namePart, ignoreCase = true)) return i
        }
        return fallback
    }

    override fun close() = interpreter.close()

    private fun loadModel(context: Context): MappedByteBuffer {
        context.assets.openFd(MODEL_ASSET).use { descriptor ->
            FileInputStream(descriptor.fileDescriptor).use { stream ->
                return stream.channel.map(
                    FileChannel.MapMode.READ_ONLY,
                    descriptor.startOffset,
                    descriptor.declaredLength,
                )
            }
        }
    }
}
