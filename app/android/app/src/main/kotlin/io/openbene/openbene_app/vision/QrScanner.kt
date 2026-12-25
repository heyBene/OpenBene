package io.openbene.openbene_app.vision

import android.media.Image
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.atomic.AtomicBoolean

data class QrDetection(
    val rawValue: String,
    val corners: List<DoubleArray>,
    val imageWidth: Int,
    val imageHeight: Int,
    val cameraPose: RigidTransform,
    val deviceInAr: PlanarPose,
    val timestampS: Double,
)

class QrScanner {
    private val scanner = BarcodeScanning.getClient(
        BarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
            .build(),
    )
    private val busy = AtomicBoolean(false)
    val detections = ConcurrentLinkedQueue<QrDetection>()

    fun process(
        image: Image,
        cameraPose: RigidTransform,
        devicePose: PlanarPose,
        timestampS: Double,
    ) {
        if (!busy.compareAndSet(false, true)) {
            image.close()
            return
        }
        val width = image.width
        val height = image.height
        val input = try {
            InputImage.fromMediaImage(image, 0)
        } catch (_: Throwable) {
            busy.set(false)
            image.close()
            return
        }
        scanner.process(input)
            .addOnSuccessListener { barcodes ->
                for (barcode in barcodes) {
                    val value = barcode.rawValue ?: continue
                    val points = barcode.cornerPoints ?: continue
                    if (points.size != 4) continue
                    detections.add(
                        QrDetection(
                            rawValue = value,
                            corners = points.map { doubleArrayOf(it.x.toDouble(), it.y.toDouble()) },
                            imageWidth = width,
                            imageHeight = height,
                            cameraPose = cameraPose,
                            deviceInAr = devicePose,
                            timestampS = timestampS,
                        ),
                    )
                }
            }
            .addOnCompleteListener {
                busy.set(false)
                image.close()
            }
    }

    fun close() {
        runCatching { scanner.close() }
        detections.clear()
    }
}
