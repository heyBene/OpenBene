package io.openbene.openbene_app.vision

import android.content.Context
import org.tensorflow.lite.Interpreter
import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.MappedByteBuffer
import java.nio.channels.FileChannel

data class Detection(val box: BoxF, val score: Float, val classId: Int)

class Detector(context: Context) : Closeable {
    companion object {
        const val INPUT_SIZE = 300
        private const val MODEL_ASSET = "models/ssd_mobilenet_v1_1_metadata.tflite"
        const val CLASS_PERSON = 0
        const val CLASS_CAT = 16
        const val CLASS_DOG = 17

        // Exact 90-slot 0-based label map embedded in ssd_mobilenet_v1_1_metadata.tflite.
        // The 10 null entries correspond to unused "???" COCO slots and must stay in place.
        private val COCO_LABELS: Array<String?> = arrayOf(
            "person",          // 0
            "bicycle",         // 1
            "car",             // 2
            "motorcycle",      // 3
            "airplane",        // 4
            "bus",             // 5
            "train",           // 6
            "truck",           // 7
            "boat",            // 8
            "traffic light",   // 9
            "fire hydrant",    // 10
            null,              // 11
            "stop sign",       // 12
            "parking meter",   // 13
            "bench",           // 14
            "bird",            // 15
            "cat",             // 16
            "dog",             // 17
            "horse",           // 18
            "sheep",           // 19
            "cow",             // 20
            "elephant",        // 21
            "bear",            // 22
            "zebra",           // 23
            "giraffe",         // 24
            null,              // 25
            "backpack",        // 26
            "umbrella",        // 27
            null,              // 28
            null,              // 29
            "handbag",         // 30
            "tie",             // 31
            "suitcase",        // 32
            "frisbee",         // 33
            "skis",            // 34
            "snowboard",       // 35
            "sports ball",     // 36
            "kite",            // 37
            "baseball bat",    // 38
            "baseball glove",  // 39
            "skateboard",      // 40
            "surfboard",       // 41
            "tennis racket",   // 42
            "bottle",          // 43
            null,              // 44
            "wine glass",      // 45
            "cup",             // 46
            "fork",            // 47
            "knife",           // 48
            "spoon",           // 49
            "bowl",            // 50
            "banana",          // 51
            "apple",           // 52
            "sandwich",        // 53
            "orange",          // 54
            "broccoli",        // 55
            "carrot",          // 56
            "hot dog",         // 57
            "pizza",           // 58
            "donut",           // 59
            "cake",            // 60
            "chair",           // 61
            "couch",           // 62
            "potted plant",    // 63
            "bed",             // 64
            null,              // 65
            "dining table",    // 66
            null,              // 67
            null,              // 68
            "toilet",          // 69
            null,              // 70
            "tv",              // 71
            "laptop",          // 72
            "mouse",           // 73
            "remote",          // 74
            "keyboard",        // 75
            "cell phone",      // 76
            "microwave",       // 77
            "oven",            // 78
            "toaster",         // 79
            "sink",            // 80
            "refrigerator",    // 81
            null,              // 82
            "book",            // 83
            "clock",           // 84
            "vase",            // 85
            "scissors",        // 86
            "teddy bear",      // 87
            "hair drier",      // 88
            "toothbrush",      // 89
        )

        fun classNameForId(id: Int): String? =
            if (id in COCO_LABELS.indices) COCO_LABELS[id] else null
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
        interpreter = Interpreter(
            loadModel(context),
            Interpreter.Options().apply {
                setNumThreads(4)
                setUseXNNPACK(true)
            },
        )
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
                    90 -> { rx = sy; ry = rawHeight - 1 - sx }
                    180 -> { rx = rawWidth - 1 - sx; ry = rawHeight - 1 - sy }
                    270 -> { rx = rawWidth - 1 - sy; ry = sx }
                    else -> { rx = sx; ry = sy }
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
