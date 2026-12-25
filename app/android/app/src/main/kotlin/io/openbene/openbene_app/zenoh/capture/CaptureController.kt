package io.openbene.openbene_app.zenoh.capture

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.os.BatteryManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.openbene.openbene_app.zenoh.CaptureFrame
import io.openbene.openbene_app.zenoh.FrameMetadata
import io.openbene.openbene_app.zenoh.ZenohTransport
import java.io.ByteArrayOutputStream
import java.util.concurrent.atomic.AtomicLong

class CaptureController(
    private val context: Context,
    private val transport: ZenohTransport,
) {
    data class Options(
        val width: Int = 1280,
        val height: Int = 720,
        val fps: Int = 15,
        val sendRgb: Boolean = true,
        val sendImu: Boolean = true,
        val sendBattery: Boolean = true,
        val legacyVideo: Boolean = false,
        val useSynthetic: Boolean = false,
    )

    data class Metrics(
        val measuredFps: Double,
        val megabytesPerSecond: Double,
        val framesSent: Long,
        val framesDropped: Long,
        val width: Int,
        val height: Int,
        val intrinsicsSource: String,
        val encodeMs: Double,
    )

    interface Listener {
        fun onCaptureState(message: String)
        fun onCaptureMetrics(metrics: Metrics)
    }

    var listener: Listener? = null

    private val imu = ImuReader(context)
    private val handler = Handler(Looper.getMainLooper())
    private val frameIds = AtomicLong(0)
    private var camera: CameraSource? = null
    private var syntheticRunning = false
    private var options = Options()
    private var intrinsicsSource = "none"
    private var framesSent = 0L
    private var framesFailed = 0L
    private var bytesSent = 0L
    private var windowStartedAt = 0L
    private var windowFrames = 0
    private var lastEncodeMs = 0.0
    private var actualWidth = 0
    private var actualHeight = 0

    fun start(settings: Options) {
        stop()
        options = settings
        actualWidth = if (settings.useSynthetic) 640 else settings.width
        actualHeight = if (settings.useSynthetic) 480 else settings.height
        windowStartedAt = System.currentTimeMillis()
        windowFrames = 0
        bytesSent = 0
        framesSent = 0
        framesFailed = 0

        if (imu.available && settings.sendImu) {
            imu.start()
            handler.post(sensorLoop)
        } else if (settings.sendBattery) {
            handler.post(sensorLoop)
        }

        if (!settings.sendRgb) {
            listener?.onCaptureState("仅发送传感器数据")
        } else if (settings.useSynthetic) {
            syntheticRunning = true
            listener?.onCaptureState("合成测试帧 640×480 @${settings.fps}fps")
            handler.post(syntheticLoop)
        } else {
            val source = CameraSource(
                context,
                object : CameraSource.Listener {
                    override fun onState(message: String) {
                        handler.post { listener?.onCaptureState(message) }
                    }

                    override fun onError(message: String) {
                        handler.post { listener?.onCaptureState(message) }
                    }

                    override fun onFrame(
                        jpeg: ByteArray,
                        timestampNs: Long,
                        width: Int,
                        height: Int,
                        intrinsics: CameraIntrinsics?,
                        encodeMs: Double,
                    ) {
                        actualWidth = width
                        actualHeight = height
                        lastEncodeMs = encodeMs
                        publishFrame(jpeg, timestampNs, width, height, intrinsics, "camera_only")
                    }
                },
            )
            camera = source
            source.start(settings.width, settings.height, settings.fps)
        }
        handler.post(statsLoop)
    }

    fun stop() {
        syntheticRunning = false
        handler.removeCallbacks(syntheticLoop)
        handler.removeCallbacks(sensorLoop)
        handler.removeCallbacks(statsLoop)
        imu.stop()
        camera?.stop()
        camera = null
    }

    private val syntheticLoop = object : Runnable {
        override fun run() {
            if (!syntheticRunning) return
            val id = frameIds.incrementAndGet()
            val startNs = SystemClock.elapsedRealtimeNanos()
            val bitmap = Bitmap.createBitmap(640, 480, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            canvas.drawColor(Color.rgb(20, 30, 46))
            val paint = Paint().apply {
                color = Color.rgb(50, 200, 150)
                style = Paint.Style.FILL
            }
            canvas.drawRect(40f, 220f, 100f + (id % 400).toFloat(), 260f, paint)
            val textPaint = Paint().apply {
                color = Color.WHITE
                textSize = 32f
                isAntiAlias = true
            }
            canvas.drawText("OpenBene Zenoh #$id", 40f, 80f, textPaint)
            val jpeg = ByteArrayOutputStream().use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 65, out)
                out.toByteArray()
            }
            bitmap.recycle()
            lastEncodeMs = (SystemClock.elapsedRealtimeNanos() - startNs) / 1_000_000.0
            actualWidth = 640
            actualHeight = 480
            publishFrame(
                jpeg = jpeg,
                timestampNs = SystemClock.elapsedRealtimeNanos(),
                width = 640,
                height = 480,
                intrinsics = CameraIntrinsics(520.0, 520.0, 320.0, 240.0, 640, 480, "synthetic"),
                trackingState = "synthetic",
                frameIdOverride = id,
            )
            val delayMs = (1000L / options.fps.coerceIn(1, 30)).coerceAtLeast(33L)
            handler.postDelayed(this, delayMs)
        }
    }

    private fun publishFrame(
        jpeg: ByteArray,
        timestampNs: Long,
        width: Int,
        height: Int,
        intrinsics: CameraIntrinsics?,
        trackingState: String,
        frameIdOverride: Long? = null,
    ) {
        if (!transport.isConnected) return
        intrinsicsSource = intrinsics?.source ?: "unknown"
        val frame = CaptureFrame(
            frameId = frameIdOverride ?: frameIds.incrementAndGet(),
            timestampNs = timestampNs,
            rgbJpeg = jpeg,
            pose = if (trackingState == "synthetic") {
                floatArrayOf(1f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 0f, 1f)
            } else {
                null
            },
            metadata = FrameMetadata(
                width = width,
                height = height,
                fx = intrinsics?.fx ?: 0.0,
                fy = intrinsics?.fy ?: 0.0,
                cx = intrinsics?.cx ?: 0.0,
                cy = intrinsics?.cy ?: 0.0,
                trackingState = trackingState,
                depthSource = "none",
            ),
        )
        runCatching { transport.publishCaptureFrame(frame, legacyVideo = options.legacyVideo) }
            .onSuccess {
                framesSent++
                windowFrames++
                bytesSent += jpeg.size
            }
            .onFailure { framesFailed++ }
    }

    private val sensorLoop = object : Runnable {
        override fun run() {
            val sample = imu.latest
            val accel = if (options.sendImu) sample?.accelerometer else null
            val gyro = if (options.sendImu) sample?.gyroscope else null
            val battery = if (options.sendBattery) batteryLevel() else null
            if ((accel != null || gyro != null || battery != null) && transport.isConnected) {
                runCatching { transport.publishSensors(accel, gyro, battery) }
            }
            handler.postDelayed(this, 50L)
        }
    }

    private val statsLoop = object : Runnable {
        override fun run() {
            val now = System.currentTimeMillis()
            val elapsed = (now - windowStartedAt).coerceAtLeast(1) / 1000.0
            val fps = windowFrames / elapsed
            val mbps = bytesSent / 1_000_000.0 / elapsed
            listener?.onCaptureMetrics(
                Metrics(
                    measuredFps = fps,
                    megabytesPerSecond = mbps,
                    framesSent = framesSent,
                    framesDropped = framesFailed,
                    width = actualWidth,
                    height = actualHeight,
                    intrinsicsSource = intrinsicsSource,
                    encodeMs = lastEncodeMs,
                ),
            )
            windowStartedAt = now
            windowFrames = 0
            bytesSent = 0
            handler.postDelayed(this, 1000L)
        }
    }

    private fun batteryLevel(): Double? {
        val manager = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager ?: return null
        val percent = manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (percent in 0..100) percent / 100.0 else null
    }
}
