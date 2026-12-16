package io.openbene.followcam

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.TextureView
import android.view.View
import io.openbene.followcam.ble.OpenBotBle
import io.openbene.followcam.follow.FollowExecutor
import io.openbene.followcam.follow.FollowTestOptions
import io.openbene.followcam.follow.PersonDetection
import io.openbene.followcam.follow.PersonBox
import io.openbene.followcam.follow.PwmSettings
import io.openbene.followcam.vision.CameraFeed
import io.openbene.followcam.vision.Detector
import io.openbene.followcam.vision.VisionMath
import io.openbene.followcam.vision.YuvFrame
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.ceil

data class FollowUiState(
    val status: String = "",
    val following: Boolean = false,
    val pending: Boolean = false,
    val countdown: Int? = null,
    val connected: Boolean = false,
    val robotName: String = "未连接",
    val controlsVisible: Boolean = false,
    val modelName: String = "SSD MobileNet 300",
)

class FollowSession(
    context: Context,
    private val textureView: TextureView,
    private val listener: Listener,
) : CameraFeed.Listener, OpenBotBle.Listener {
    interface Listener {
        fun onState(state: FollowUiState)
    }

    @Volatile
    var settings: FollowSettings = FollowSettingsStore.load(context)
        private set

    val modelName: String get() = detector?.modelName ?: "SSD MobileNet 300"
    val connected: Boolean get() = ble.connected
    val robotName: String get() = ble.deviceName

    private val appContext = context.applicationContext
    private val handler = Handler(Looper.getMainLooper())
    private val inference = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "followcam-detect").apply { priority = Thread.NORM_PRIORITY }
    }
    private val busy = AtomicBoolean(false)
    private val camera = CameraFeed(context, textureView, this)
    private val ble = OpenBotBle(context, this)
    private val executor = FollowExecutor(ble, pwm())

    @Volatile
    private var detector: Detector? = null
    private var lastFrameAt = -1.0
    private var lastScanStartedAt = 0.0
    private var statusText = ""
    private var started = false
    @Volatile
    private var resumed = false
    @Volatile
    private var viewAspect = 16f / 9f
    private var controlsVisible = false
    private var lastState = FollowUiState()

    private val hideControls = Runnable {
        controlsVisible = false
        publish()
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (!resumed) return
            tick()
            handler.postDelayed(this, 50L)
        }
    }

    fun start() {
        if (started) {
            resume()
            return
        }
        started = true
        resumed = true
        executor.applyOptions(options())
        camera.start()
        ble.setForeground(true)
        handler.removeCallbacks(ticker)
        handler.post(ticker)
        publish()
    }

    fun resume() {
        if (resumed) return
        resumed = true
        camera.start()
        ble.setForeground(true)
        handler.removeCallbacks(ticker)
        handler.post(ticker)
        publish()
    }

    fun pause() {
        if (!resumed) return
        resumed = false
        stopFollowing("App 切到后台，已停车。")
        camera.stop()
        ble.setForeground(false)
        handler.removeCallbacks(ticker)
    }

    fun onDisplayChanged() {
        if (!resumed) return
        stopFollowing("屏幕方向变化，已停车。")
        camera.stop()
        handler.postDelayed({ if (resumed) camera.start() }, 200L)
    }

    fun release() {
        resumed = false
        started = false
        handler.removeCallbacksAndMessages(null)
        executor.stop("App 已关闭。")
        camera.stop()
        ble.close()
        // Close behind any inference that is already running; TFLite cannot be
        // interrupted safely in the middle of a native call.
        runCatching {
            inference.execute {
                detector?.close()
                detector = null
            }
        }
        inference.shutdown()
    }

    fun toggleControls() {
        controlsVisible = !controlsVisible
        scheduleHide()
        publish()
    }

    fun showControls() {
        controlsVisible = true
        scheduleHide()
        publish()
    }

    private fun scheduleHide() {
        handler.removeCallbacks(hideControls)
        if (controlsVisible) handler.postDelayed(hideControls, 5_000L)
    }

    fun setTarget(target: TargetClass) {
        if (settings.target == target) return
        executor.stop("目标已切换，请重新开始。")
        settings = settings.copy(target = target)
        applySettings()
        showControls()
    }

    fun updateSettings(value: FollowSettings) {
        settings = value
        applySettings()
    }

    private fun applySettings() {
        FollowSettingsStore.save(appContext, settings)
        executor.applyPwm(pwm())
        executor.applyOptions(options())
        statusText = executor.status
        publish()
    }

    fun showStatus(message: String) {
        statusText = message
        showControls()
    }

    fun reconnect() {
        ble.reconnect()
        showControls()
    }

    fun startFollowing() {
        if (!ble.connected) {
            statusText = "先连接底盘。"
            showControls()
            return
        }
        executor.applyPwm(pwm())
        executor.applyOptions(options())
        executor.requestStart(now(), delayS = 3.0)
        showControls()
    }

    fun stopFollowing(reason: String = "已停车。") {
        executor.stop(reason)
        ble.stop()
        statusText = reason
        publish()
    }

    private fun pwm() = PwmSettings(
        drivePwm = settings.drivePwm,
        leftTurnPwm = settings.turnPwm,
        rightTurnPwm = settings.turnPwm,
    )

    private fun options() = FollowTestOptions().apply {
        stopWhenNear = false // Camera2 exposes no scene depth; same as a non-LiDAR iPhone.
        pauseBeforeReversal = true
        stopDistanceM = settings.stopDistanceM
    }

    private fun now(): Double = SystemClock.elapsedRealtimeNanos() / 1_000_000_000.0

    private fun tick() {
        val time = now()
        val visible = textureView.parent as? View
        val visibleWidth = visible?.width ?: textureView.width
        val visibleHeight = visible?.height ?: textureView.height
        if (visibleWidth > 0 && visibleHeight > 0) {
            viewAspect = visibleWidth.toFloat() / visibleHeight
        }
        if (busy.get() && time - lastScanStartedAt > 1.0) busy.set(false)
        val fresh = lastFrameAt > 0 && time - lastFrameAt <= 0.5 && camera.isRunning
        val wasRunning = executor.active || executor.pending != null
        executor.tick(time, fresh, ble.connected)
        if (wasRunning && !executor.active && executor.pending == null) {
            statusText = executor.status
        }
        publish()
    }

    private fun publish() {
        val isPending = executor.pending != null
        val deadline = executor.deadlineS
        val countdown = if (isPending && deadline != null) {
            maxOf(0, ceil(deadline - now()).toInt())
        } else {
            null
        }
        val status = if (executor.active || isPending) executor.status else statusText
        val state = FollowUiState(
            status = status,
            following = executor.active,
            pending = isPending,
            countdown = countdown,
            connected = ble.connected,
            robotName = ble.deviceName,
            controlsVisible = controlsVisible,
            modelName = modelName,
        )
        if (state != lastState) {
            lastState = state
            listener.onState(state)
        }
    }

    override fun onFrame(frame: YuvFrame) {
        if (!resumed) return
        if (!busy.compareAndSet(false, true)) return
        lastScanStartedAt = now()
        val snapshot = settings
        val aspect = viewAspect
        val accepted = runCatching {
            inference.execute {
                var mapped: List<PersonDetection>? = null
                var failure: String? = null
                try {
                    val activeDetector = detector ?: Detector(appContext).also { detector = it }
                    val frameAspect = frame.uprightWidth.toFloat() / frame.uprightHeight
                    mapped = activeDetector.detect(frame)
                        .asSequence()
                        .filter { it.classId == snapshot.target.cocoId && it.score >= snapshot.confidence }
                        .mapNotNull { detection ->
                            val visible = VisionMath.visibleBox(detection.box, frameAspect, aspect)
                                ?: return@mapNotNull null
                            if (visible.width <= 0.02f || visible.height <= 0.02f) return@mapNotNull null
                            val centreX = if (snapshot.mirrorSteering) 1f - visible.centreX else visible.centreX
                            PersonDetection(
                                box = PersonBox(
                                    centreX = centreX.toDouble(),
                                    centreY = visible.centreY.toDouble(),
                                    width = visible.width.toDouble(),
                                    height = visible.height.toDouble(),
                                ),
                                confidence = detection.score.toDouble(),
                                distanceM = null,
                            )
                        }
                        .toList()
                } catch (error: Throwable) {
                    failure = error.message ?: error.javaClass.simpleName
                }
                handler.post {
                    try {
                        val detections = mapped
                        if (resumed && detections != null) {
                            executor.observeDetections(detections, frame.timestampS)
                            lastFrameAt = frame.timestampS
                        }
                        if (failure != null) statusText = "检测失败：$failure"
                        publish()
                    } finally {
                        busy.set(false)
                    }
                }
            }
        }.isSuccess
        if (!accepted) busy.set(false)
    }

    // CameraFeed.Listener
    override fun onState(message: String) {
        handler.post {
            if (resumed) statusText = message
            publish()
        }
    }

    override fun onError(message: String) {
        handler.post {
            stopFollowing(message)
            showControls()
        }
    }

    // OpenBotBle.Listener
    override fun onLink(connected: Boolean, name: String, message: String) {
        if (!connected && executor.active) {
            statusText = message
        } else if (!executor.active && executor.pending == null) {
            statusText = message
        }
        publish()
    }

    override fun onBumper(id: String) {
        statusText = "检测到碰撞（$id），已停车。"
        executor.stop(statusText)
        ble.stop()
        ble.clearBumper()
        publish()
    }
}
