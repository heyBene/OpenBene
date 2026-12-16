package io.openbene.followcam.vision

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.Image
import android.media.ImageReader
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.util.Size
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.min

/** Camera2 preview plus a YUV analysis stream for the detector. */
class CameraFeed(
    private val context: Context,
    private val textureView: TextureView,
    private val listener: Listener,
) : TextureView.SurfaceTextureListener {

    interface Listener {
        fun onFrame(frame: YuvFrame)
        fun onState(message: String)
        fun onError(message: String)
    }

    private val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var worker: HandlerThread? = null
    private var handler: Handler? = null
    private var device: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var reader: ImageReader? = null
    private var previewSurface: Surface? = null
    private var previewSize = Size(1280, 720)
    private var analysisSize = Size(640, 480)
    private var rotation = 0
    private var lastCopyAt = 0L
    private var afModes: IntArray? = null
    private var generation = 0

    @Volatile
    var isRunning = false
        private set

    init {
        textureView.surfaceTextureListener = this
    }

    fun start() {
        if (isRunning) return
        isRunning = true
        if (textureView.isAvailable) {
            openCamera()
        }
    }

    fun stop() {
        generation += 1
        isRunning = false
        runCatching { session?.close() }
        session = null
        runCatching { device?.close() }
        device = null
        runCatching { reader?.close() }
        reader = null
        runCatching { previewSurface?.release() }
        previewSurface = null
        worker?.quitSafely()
        worker = null
        handler = null
    }

    @SuppressLint("MissingPermission")
    private fun openCamera() {
        if (!isRunning) return
        val thread = HandlerThread("followcam-camera").also { it.start() }
        worker = thread
        handler = Handler(thread.looper)
        try {
            val cameraId = pickCamera()
            val characteristics = manager.getCameraCharacteristics(cameraId)
            val map = characteristics.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
            previewSize = choosePreviewSize(map?.getOutputSizes(SurfaceTexture::class.java)?.toList())
            analysisSize = chooseAnalysisSize(map?.getOutputSizes(ImageFormat.YUV_420_888)?.toList())
            val sensor = characteristics.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
            rotation = VisionMath.rotationDegrees(sensor, displayRotationDegrees())
            afModes = characteristics.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES)
            reader = ImageReader.newInstance(
                analysisSize.width,
                analysisSize.height,
                ImageFormat.YUV_420_888,
                3,
            ).also { it.setOnImageAvailableListener({ source -> onImageAvailable(source) }, handler) }
            listener.onState("相机 ${analysisSize.width}×${analysisSize.height} · 旋转 $rotation°")
            val sessionGen = ++generation
            manager.openCamera(cameraId, deviceCallback(sessionGen), handler)
        } catch (error: CameraAccessException) {
            listener.onError("相机打开失败：${error.message}")
            stop()
        } catch (error: IllegalArgumentException) {
            listener.onError("相机配置失败：${error.message}")
            stop()
        } catch (error: SecurityException) {
            listener.onError("没有相机权限。")
            stop()
        }
    }

    private fun displayRotationDegrees(): Int = when (windowManager.defaultDisplay.rotation) {
        Surface.ROTATION_90 -> 90
        Surface.ROTATION_180 -> 180
        Surface.ROTATION_270 -> 270
        else -> 0
    }

    private fun pickCamera(): String {
        val ids = manager.cameraIdList
        if (ids.isEmpty()) throw IllegalArgumentException("没有可用相机")
        val back = ids.filter {
            manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) ==
                CameraCharacteristics.LENS_FACING_BACK
        }
        if (back.isEmpty()) return ids.first()
        // Some phones expose the ultra-wide lens first. A normal phone main
        // camera sits around 70–80° horizontal FOV; pick the closest one so
        // close-up faces and objects do not get the ultra-wide stretch.
        return back.minByOrNull { id -> abs(horizontalFov(id) - 75.0) } ?: back.first()
    }

    private fun horizontalFov(cameraId: String): Double {
        val characteristics = manager.getCameraCharacteristics(cameraId)
        val focal = characteristics
            .get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
            ?.firstOrNull()
            ?: return 75.0
        val size = characteristics.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
            ?: return 75.0
        if (focal <= 0f || size.width <= 0f) return 75.0
        return Math.toDegrees(2.0 * atan(size.width / (2.0 * focal)))
    }

    private fun choosePreviewSize(sizes: List<Size>?): Size {
        if (sizes.isNullOrEmpty()) return Size(1280, 720)
        sizes.firstOrNull { it.width == 1280 && it.height == 720 }?.let { return it }
        val landscape = sizes.filter {
            it.width >= it.height && it.width <= 1920 &&
                abs(it.width.toFloat() / it.height - 16f / 9f) < 0.12f
        }
        return landscape.minByOrNull { abs(it.width - 1280) } ?: sizes.maxByOrNull { it.width * it.height } ?: Size(1280, 720)
    }

    private fun chooseAnalysisSize(sizes: List<Size>?): Size {
        if (sizes.isNullOrEmpty()) return Size(640, 480)
        sizes.firstOrNull { it.width == 640 && it.height == 480 }?.let { return it }
        sizes.firstOrNull { it.width == 640 && it.height == 360 }?.let { return it }
        return sizes
            .filter { it.width <= 1280 && it.width >= 480 }
            .minByOrNull { abs(it.width * it.height - 640 * 480) }
            ?: sizes.minByOrNull { it.width } ?: Size(640, 480)
    }

    private fun deviceCallback(sessionGen: Int) = object : CameraDevice.StateCallback() {
        override fun onOpened(camera: CameraDevice) {
            if (!isRunning || sessionGen != generation) {
                camera.close()
                return
            }
            device = camera
            createSession(camera, sessionGen)
        }

        override fun onDisconnected(camera: CameraDevice) {
            camera.close()
            if (sessionGen != generation) return
            device = null
            if (!isRunning) return
            isRunning = false
            listener.onError("相机断开，已停车。")
        }

        override fun onError(camera: CameraDevice, error: Int) {
            camera.close()
            if (sessionGen != generation) return
            device = null
            if (!isRunning) return
            isRunning = false
            listener.onError("相机错误 $error，已停车。")
        }
    }

    private fun createSession(camera: CameraDevice, sessionGen: Int) {
        val texture = textureView.surfaceTexture ?: return
        texture.setDefaultBufferSize(previewSize.width, previewSize.height)
        val surface = Surface(texture)
        previewSurface = surface
        val analysis = reader?.surface ?: return
        runCatching {
            @Suppress("DEPRECATION")
            camera.createCaptureSession(listOf(surface, analysis), sessionCallback(sessionGen), handler)
        }.onFailure { listener.onError("相机会话失败：${it.message}") }
    }

    private fun sessionCallback(sessionGen: Int) = object : CameraCaptureSession.StateCallback() {
        override fun onConfigured(configured: CameraCaptureSession) {
            if (!isRunning || sessionGen != generation) {
                configured.close()
                return
            }
            session = configured
            val camera = device ?: return
            val preview = previewSurface ?: return
            val analysis = reader?.surface ?: return
            runCatching {
                val request = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                    addTarget(preview)
                    addTarget(analysis)
                    set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
                    set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
                    if (afModes?.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE) == true) {
                        set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
                    }
                }
                configured.setRepeatingRequest(request.build(), null, handler)
                configureTransform()
                listener.onState("相机已就绪")
            }.onFailure { listener.onError("相机启动失败：${it.message}") }
        }

        override fun onConfigureFailed(session: CameraCaptureSession) {
            if (sessionGen != generation) return
            listener.onError("相机会话配置失败。")
        }
    }

    private fun configureTransform() {
        val parent = textureView.parent as? View ?: return
        val parentWidth = parent.width
        val parentHeight = parent.height
        if (parentWidth <= 0 || parentHeight <= 0) return
        // Size the view exactly like the camera buffer (same aspect), scale it
        // uniformly until it covers the screen, and let the parent clip. This
        // keeps circles round at every screen aspect; no hand-written matrix.
        val layout = VisionMath.previewLayout(
            parentWidth = parentWidth,
            parentHeight = parentHeight,
            previewWidth = previewSize.width,
            previewHeight = previewSize.height,
            rotation = rotation,
        )
        val width = layout.width
        val height = layout.height
        val params = textureView.layoutParams as? FrameLayout.LayoutParams
            ?: FrameLayout.LayoutParams(width, height)
        if (params.width != width || params.height != height || params.gravity != Gravity.CENTER) {
            params.width = width
            params.height = height
            params.gravity = Gravity.CENTER
            textureView.layoutParams = params
        }
        textureView.setTransform(Matrix())
        textureView.rotation = if (rotation == 180) 180f else 0f
    }

    private fun onImageAvailable(source: ImageReader) {
        if (source !== reader) return
        val image = runCatching { source.acquireLatestImage() }.getOrNull() ?: return
        try {
            if (!isRunning) return
            val now = SystemClock.elapsedRealtimeNanos()
            if (now - lastCopyAt < FRAME_INTERVAL_NS) return
            val planes = image.planes
            if (planes.size < 3) return
            lastCopyAt = now
            val width = image.width
            val height = image.height
            val yPlane = planes[0]
            val uPlane = planes[1]
            val vPlane = planes[2]
            val y = ByteArray(yPlane.rowStride * (height - 1) + width)
            val rows = (height + 1) / 2
            val cols = (width + 1) / 2
            val u = ByteArray(uPlane.rowStride * (rows - 1) + uPlane.pixelStride * (cols - 1) + 1)
            val v = ByteArray(vPlane.rowStride * (rows - 1) + vPlane.pixelStride * (cols - 1) + 1)
            copyPlane(yPlane, y)
            copyPlane(uPlane, u)
            copyPlane(vPlane, v)
            listener.onFrame(
                YuvFrame(
                    y = y,
                    u = u,
                    v = v,
                    width = width,
                    height = height,
                    yRowStride = yPlane.rowStride,
                    uRowStride = uPlane.rowStride,
                    uPixelStride = uPlane.pixelStride,
                    vRowStride = vPlane.rowStride,
                    vPixelStride = vPlane.pixelStride,
                    rotationDegrees = rotation,
                    timestampS = now / 1_000_000_000.0,
                ),
            )
        } catch (error: Exception) {
            listener.onError("取帧失败：${error.message}")
        } finally {
            image.close()
        }
    }

    private fun copyPlane(plane: Image.Plane, destination: ByteArray) {
        val buffer = plane.buffer.duplicate()
        buffer.rewind()
        buffer.get(destination, 0, min(buffer.remaining(), destination.size))
    }

    override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) {
        if (isRunning) openCamera()
    }

    override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) {
                textureView.post { configureTransform() }
    }

    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean = true

    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) = Unit

    companion object {
        private const val FRAME_INTERVAL_NS = 66_000_000L
    }
}
