package io.openbene.openbene_app.vision

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Gravity
import android.view.TextureView
import android.view.View
import android.widget.FrameLayout
import androidx.core.content.ContextCompat
import com.google.ar.core.ArCoreApk
import com.google.ar.core.AugmentedImage
import com.google.ar.core.AugmentedImageDatabase
import com.google.ar.core.Config
import com.google.ar.core.Frame
import com.google.ar.core.Plane
import com.google.ar.core.Session
import com.google.ar.core.TrackingState
import com.google.ar.core.exceptions.CameraNotAvailableException
import com.google.ar.core.exceptions.NotYetAvailableException
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10

class VisionArBridge(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "io.openbene.app/vision/methods"
        const val EVENT_CHANNEL = "io.openbene.app/vision/events"
        const val PREVIEW_VIEW_TYPE = "io.openbene.app/vision_preview"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    @Volatile
    private var currentMode: String = "idle"
    @Volatile
    private var targetClass: String = "person"
    @Volatile
    private var mirrorSteering: Boolean = false
    private var activeView: VisionPreviewView? = null

    fun attach(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(this)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(this)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            PREVIEW_VIEW_TYPE,
            VisionPreviewFactory(activity, this),
        )
    }

    fun detach() {
        activeView?.dispose()
        activeView = null
        eventSink = null
    }

    fun bindView(view: VisionPreviewView) {
        activeView?.stopAll()
        activeView = view
        view.applyMode(currentMode, targetClass, mirrorSteering, forceRestart = true)
    }

    fun unbindView(view: VisionPreviewView) {
        if (activeView === view) {
            activeView = null
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getCapabilities" -> {
                val arSupported = runCatching {
                    ArCoreApk.getInstance().checkAvailability(activity).isSupported
                }.getOrDefault(false)
                result.success(
                    mapOf(
                        "depthSupported" to false,
                        "arSupported" to arSupported,
                        "detectorName" to "SSD MobileNet 300",
                        "platform" to "android",
                    ),
                )
            }
            "setMode" -> {
                currentMode = call.argument<String>("mode") ?: "idle"
                targetClass = call.argument<String>("targetClass") ?: targetClass
                mirrorSteering = call.argument<Boolean>("mirrorSteering") ?: mirrorSteering
                val forceRestart = call.argument<Boolean>("forceRestart") ?: false
                activeView?.applyMode(currentMode, targetClass, mirrorSteering, forceRestart = forceRestart)
                result.success(null)
            }
            "setFollowConfig" -> {
                targetClass = call.argument<String>("targetClass") ?: targetClass
                mirrorSteering = call.argument<Boolean>("mirrorSteering") ?: mirrorSteering
                activeView?.updateFollowConfig(targetClass, mirrorSteering)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun emit(payload: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(payload) }
    }
}

class VisionPreviewFactory(
    private val activity: Activity,
    private val bridge: VisionArBridge,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        VisionPreviewView(activity, bridge)
}

class VisionPreviewView(
    private val activity: Activity,
    private val bridge: VisionArBridge,
) : PlatformView, GLSurfaceView.Renderer {

    private val container = FrameLayout(activity).apply {
        setBackgroundColor(0xFF101820.toInt())
    }
    private val detectExecutor = Executors.newSingleThreadExecutor()
    private val detecting = AtomicBoolean(false)

    private var textureView: TextureView? = null
    private var cameraFeed: CameraFeed? = null
    private var detector: Detector? = null

    private var glView: GLSurfaceView? = null
    private var arSession: Session? = null
    private var backgroundRenderer = CameraBackgroundRenderer()
    private var rotationHelper = DisplayRotationHelper(activity)
    private var qrScanner: QrScanner? = null
    private var knownFloorY: Double? = null
    private var lastQrAtS = -10.0
    private var lastPoseEmitS = -10.0

    @Volatile
    private var mode = "idle"
    @Volatile
    private var targetClass = "person"
    @Volatile
    private var mirrorSteering = false

    private val markerPayloadMap = mapOf(
        "openbene:mk_entrance" to "mk_entrance",
        "openbene:mk_junction" to "mk_junction",
        "openbene:mk_room101" to "mk_room101",
        "openbene:mk_room102" to "mk_room102",
    )
    private val markerImages = listOf(
        "mk_entrance" to "markers/openbene_mk_entrance.png",
        "mk_junction" to "markers/openbene_mk_junction.png",
        "mk_room101" to "markers/openbene_mk_room101.png",
        "mk_room102" to "markers/openbene_mk_room102.png",
    )

    init {
        container.addOnLayoutChangeListener { _, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom ->
            val widthChanged = (right - left) != (oldRight - oldLeft)
            val heightChanged = (bottom - top) != (oldBottom - oldTop)
            if (widthChanged || heightChanged) {
                cameraFeed?.configureTransform()
            }
        }
        bridge.bindView(this)
    }

    override fun getView(): View = container

    override fun dispose() {
        stopAll()
        detectExecutor.shutdownNow()
        runCatching { detector?.close() }
        detector = null
        bridge.unbindView(this)
    }

    fun updateFollowConfig(target: String, mirror: Boolean) {
        targetClass = target
        mirrorSteering = mirror
    }

    fun applyMode(
        nextMode: String,
        nextTarget: String,
        nextMirror: Boolean,
        forceRestart: Boolean = false,
    ) {
        targetClass = nextTarget
        mirrorSteering = nextMirror
        val alreadyRunning = mode == "idle" || cameraFeed?.isRunning == true || arSession != null
        if (!forceRestart && mode == nextMode && alreadyRunning) return

        stopAll()
        if (nextMode == "idle") {
            bridge.emit(mapOf("event" to "status", "message" to "相机待机"))
            return
        }

        if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            mode = "idle"
            bridge.emit(mapOf("event" to "error", "message" to "缺少相机权限"))
            return
        }

        mode = nextMode
        when (nextMode) {
            "preview" -> startCameraMode(runDetector = false)
            "follow" -> startCameraMode(runDetector = true)
            "navigate" -> startArCoreMode()
            else -> {
                mode = "idle"
                bridge.emit(mapOf("event" to "status", "message" to "相机待机"))
            }
        }
    }

    fun stopAll() {
        cameraFeed?.stop()
        cameraFeed = null
        textureView = null
        rotationHelper.onPause()
        glView?.onPause()
        glView = null
        runCatching { arSession?.close() }
        arSession = null
        qrScanner?.close()
        qrScanner = null
        container.removeAllViews()
        mode = "idle"
    }

    private fun startCameraMode(runDetector: Boolean) {
        val tv = TextureView(activity)
        textureView = tv
        container.addView(
            tv,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
                Gravity.CENTER,
            ),
        )
        if (runDetector && detector == null) {
            runCatching { detector = Detector(activity) }.onFailure {
                bridge.emit(mapOf("event" to "error", "message" to "加载检测模型失败：${it.message}"))
            }
        }
        val feed = CameraFeed(
            activity,
            tv,
            object : CameraFeed.Listener {
                override fun onFrame(frame: YuvFrame) {
                    if (runDetector && mode == "follow") {
                        scheduleDetect(frame)
                    }
                }

                override fun onState(message: String) {
                    bridge.emit(mapOf("event" to "status", "message" to message))
                }

                override fun onError(message: String) {
                    bridge.emit(mapOf("event" to "error", "message" to message))
                }
            },
        )
        cameraFeed = feed
        feed.start()
    }

    private fun scheduleDetect(frame: YuvFrame) {
        val activeDetector = detector ?: return
        if (!detecting.compareAndSet(false, true)) return
        val desiredTarget = targetClass
        val mirror = mirrorSteering
        val viewWidth = container.width.coerceAtLeast(1)
        val viewHeight = container.height.coerceAtLeast(1)
        detectExecutor.execute {
            val startedNs = SystemClock.elapsedRealtimeNanos()
            try {
                val frameAspect = frame.uprightWidth.toFloat() / frame.uprightHeight.coerceAtLeast(1)
                val viewAspect = viewWidth.toFloat() / viewHeight
                val rawDetections = activeDetector.detect(frame)
                val mapped = ArrayList<Map<String, Any?>>()
                for (d in rawDetections) {
                    val className = Detector.classNameForId(d.classId) ?: continue
                    if (className != desiredTarget) continue
                    val visible = VisionMath.visibleBox(d.box, frameAspect, viewAspect) ?: continue
                    val cx = if (mirror) (1.0 - visible.centreX.toDouble()) else visible.centreX.toDouble()
                    mapped.add(
                        mapOf(
                            "centreX" to cx,
                            "centreY" to visible.centreY.toDouble(),
                            "width" to visible.width.toDouble(),
                            "height" to visible.height.toDouble(),
                            "confidence" to d.score.toDouble(),
                            "className" to className,
                            "distanceM" to null,
                        ),
                    )
                }
                val processingMs = (SystemClock.elapsedRealtimeNanos() - startedNs) / 1_000_000.0
                bridge.emit(
                    mapOf(
                        "event" to "detections",
                        "timestampS" to frame.timestampS,
                        "trackingNormal" to true,
                        "processingMs" to processingMs,
                        "detectorName" to activeDetector.modelName,
                        "detections" to mapped,
                    ),
                )
            } catch (error: Exception) {
                bridge.emit(mapOf("event" to "error", "message" to "检测失败：${error.message}"))
            } finally {
                detecting.set(false)
            }
        }
    }

    private fun startArCoreMode() {
        val available = runCatching {
            ArCoreApk.getInstance().checkAvailability(activity).isSupported
        }.getOrDefault(false)
        if (!available) {
            mode = "idle"
            bridge.emit(mapOf("event" to "error", "message" to "当前设备不支持 ARCore，无法启用室内锚点导航"))
            return
        }
        try {
            val session = Session(activity)
            val config = Config(session).apply {
                focusMode = Config.FocusMode.AUTO
                updateMode = Config.UpdateMode.LATEST_CAMERA_IMAGE
                planeFindingMode = Config.PlaneFindingMode.HORIZONTAL
                lightEstimationMode = Config.LightEstimationMode.DISABLED
                depthMode = Config.DepthMode.DISABLED
                buildMarkerDatabase(session)?.let { augmentedImageDatabase = it }
            }
            session.configure(config)
            session.resume()
            arSession = session
            qrScanner = QrScanner()
            knownFloorY = null
            lastQrAtS = -10.0
            lastPoseEmitS = -10.0
            backgroundRenderer = CameraBackgroundRenderer()
            rotationHelper = DisplayRotationHelper(activity)
            rotationHelper.onResume()

            val surface = GLSurfaceView(activity).apply {
                preserveEGLContextOnPause = true
                setEGLContextClientVersion(2)
                setEGLConfigChooser(8, 8, 8, 8, 16, 0)
                setRenderer(this@VisionPreviewView)
                renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
            }
            glView = surface
            container.addView(
                surface,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )
            bridge.emit(mapOf("event" to "status", "message" to "ARCore 已启动，请对准地面定位锚点"))
        } catch (error: Throwable) {
            mode = "idle"
            bridge.emit(mapOf("event" to "error", "message" to "ARCore 启动失败：${error.message}"))
        }
    }

    private fun buildMarkerDatabase(session: Session): AugmentedImageDatabase? {
        val database = AugmentedImageDatabase(session)
        var added = 0
        for ((markerId, assetPath) in markerImages) {
            val bitmap = runCatching {
                activity.assets.open(assetPath).use { BitmapFactory.decodeStream(it) }
            }.getOrNull() ?: continue
            database.addImage(markerId, bitmap, 0.2f)
            added += 1
        }
        return if (added > 0) database else null
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0.05f, 0.07f, 0.1f, 1.0f)
        backgroundRenderer.createOnGlThread()
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        GLES20.glViewport(0, 0, width, height)
        rotationHelper.onSurfaceChanged(width, height)
    }

    override fun onDrawFrame(gl: GL10?) {
        val session = arSession ?: return
        rotationHelper.updateSessionIfNeeded(session)
        runCatching { session.setCameraTextureName(backgroundRenderer.cameraTextureId) }.onFailure { return }
        val frame: Frame = try {
            session.update()
        } catch (_: CameraNotAvailableException) {
            return
        }
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        backgroundRenderer.draw(frame)

        val nowS = frame.timestamp / 1_000_000_000.0
        val tracking = frame.camera.trackingState == TrackingState.TRACKING
        val cameraTransform = RigidTransform.fromPose(frame.camera.pose)
        val devicePose = MarkerGeometry.deviceInAr(cameraTransform)

        if (knownFloorY == null) {
            for (plane in session.getAllTrackables(Plane::class.java)) {
                if (plane.trackingState == TrackingState.TRACKING &&
                    plane.subsumedBy == null &&
                    plane.type == Plane.Type.HORIZONTAL_UPWARD_FACING
                ) {
                    knownFloorY = plane.centerPose.translation[1].toDouble()
                    break
                }
            }
        }

        var markerId: String? = null
        var markerPose: PlanarPose? = null
        var fixSource: String? = null

        for (image in session.getAllTrackables(AugmentedImage::class.java)) {
            if (image.trackingState != TrackingState.TRACKING) continue
            markerId = image.name
            markerPose = MarkerGeometry.markerInArFromImagePose(RigidTransform.fromPose(image.centerPose))
            knownFloorY = image.centerPose.translation[1].toDouble()
            fixSource = "ar_image"
            break
        }

        val scanner = qrScanner
        if (scanner != null) {
            var qr = scanner.detections.poll()
            while (qr != null) {
                val id = markerPayloadMap[qr.rawValue.trim()]
                if (id != null && markerId == null) {
                    val intrinsics = intrinsicsFor(frame, qr)
                    val solved = MarkerGeometry.markerPoseFromQuad(
                        corners = qr.corners,
                        intrinsics = intrinsics,
                        cameraPose = qr.cameraPose,
                        floorY = knownFloorY,
                        deviceYawRad = qr.deviceInAr.yawRad,
                    )
                    if (solved != null) {
                        markerId = id
                        markerPose = solved
                        fixSource = "qr"
                    }
                }
                qr = scanner.detections.poll()
            }
            if (nowS - lastQrAtS > 0.25) {
                lastQrAtS = nowS
                val image = try {
                    frame.acquireCameraImage()
                } catch (_: NotYetAvailableException) {
                    null
                } catch (_: Exception) {
                    null
                }
                if (image != null) {
                    scanner.process(image, cameraTransform, devicePose, nowS)
                }
            }
        }

        if (markerId != null || nowS - lastPoseEmitS >= 0.08) {
            lastPoseEmitS = nowS
            bridge.emit(
                mapOf(
                    "event" to "ar_pose",
                    "timestampS" to nowS,
                    "trackingNormal" to tracking,
                    "deviceX" to devicePose.x,
                    "deviceY" to devicePose.y,
                    "deviceYawRad" to devicePose.yawRad,
                    "markerId" to markerId,
                    "markerX" to markerPose?.x,
                    "markerY" to markerPose?.y,
                    "markerYawRad" to markerPose?.yawRad,
                    "fixSource" to fixSource,
                ),
            )
        }
    }

    private fun intrinsicsFor(frame: Frame, qr: QrDetection): ArCameraIntrinsics {
        return runCatching {
            val intrinsics = frame.camera.imageIntrinsics
            val dims = intrinsics.imageDimensions
            if (dims[0] > 0 && dims[1] > 0) {
                val sx = qr.imageWidth.toDouble() / dims[0]
                val sy = qr.imageHeight.toDouble() / dims[1]
                ArCameraIntrinsics(
                    fx = intrinsics.focalLength[0] * sx,
                    fy = intrinsics.focalLength[1] * sy,
                    cx = intrinsics.principalPoint[0] * sx,
                    cy = intrinsics.principalPoint[1] * sy,
                    width = qr.imageWidth,
                    height = qr.imageHeight,
                )
            } else {
                ArCameraIntrinsics.fromHorizontalFov(qr.imageWidth, qr.imageHeight)
            }
        }.getOrElse {
            ArCameraIntrinsics.fromHorizontalFov(qr.imageWidth, qr.imageHeight)
        }
    }
}
