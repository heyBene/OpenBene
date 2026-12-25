package io.openbene.openbene_app.zenoh

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.openbene.openbene_app.zenoh.capture.CaptureController

class ZenohBridge(context: Context) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    ZenohTransport.Listener,
    CaptureController.Listener {

    companion object {
        private const val METHOD_CHANNEL = "io.openbene.app/zenoh/methods"
        private const val EVENT_CHANNEL = "io.openbene.app/zenoh/events"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val transport = ZenohTransport(this)
    private val capture = CaptureController(context, transport).also { it.listener = this }

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    fun attach(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(this)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(this)
    }

    fun detach() {
        capture.stop()
        transport.close()
        eventSink = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "connect" -> {
                val endpoint = call.argument<String>("endpoint") ?: ""
                val robotId = call.argument<String>("robotId") ?: "rtr520"
                transport.connect(endpoint, robotId)
                result.success(null)
            }
            "disconnect" -> {
                capture.stop()
                transport.disconnect()
                result.success(null)
            }
            "startCapture" -> {
                val options = CaptureController.Options(
                    width = call.argument<Int>("width") ?: 1280,
                    height = call.argument<Int>("height") ?: 720,
                    fps = call.argument<Int>("fps") ?: 15,
                    sendRgb = call.argument<Boolean>("sendRgb") ?: true,
                    sendImu = call.argument<Boolean>("sendImu") ?: true,
                    sendBattery = call.argument<Boolean>("sendBattery") ?: true,
                    legacyVideo = call.argument<Boolean>("legacyVideo") ?: false,
                    useSynthetic = call.argument<Boolean>("useSynthetic") ?: false,
                )
                capture.start(options)
                result.success(null)
            }
            "stopCapture" -> {
                capture.stop()
                result.success(null)
            }
            "startSession" -> {
                runCatching { transport.publishSessionEvent(SessionEvent.Start) }
                result.success(null)
            }
            "stopSession" -> {
                runCatching { transport.publishSessionEvent(SessionEvent.Stop) }
                result.success(null)
            }
            "publishTelemetry" -> {
                val voltage = call.argument<Double>("voltage") ?: 0.0
                val leftRpm = call.argument<Double>("leftRpm") ?: 0.0
                val rightRpm = call.argument<Double>("rightRpm") ?: 0.0
                if (transport.isConnected) {
                    runCatching { transport.publishTelemetry(voltage, leftRpm, rightRpm) }
                }
                result.success(null)
            }
            "loopbackDrive" -> {
                val left = call.argument<Double>("left") ?: 0.4
                val right = call.argument<Double>("right") ?: 0.4
                transport.publishLoopbackDrive(left, right)
                result.success(null)
            }
            "loopbackStop" -> {
                transport.publishLoopbackStop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onState(connected: Boolean, message: String) {
        emit(mapOf("event" to "state", "connected" to connected, "message" to message))
    }

    override fun onCommand(command: RobotCommand, raw: String) {
        val payload = when (command) {
            is RobotCommand.Drive -> mapOf(
                "event" to "command",
                "cmd" to "drive",
                "left" to command.left,
                "right" to command.right,
                "seq" to command.sequence,
                "sentAtMs" to command.sentAtMs,
                "ttlMs" to command.ttlMs,
            )
            is RobotCommand.Stop -> mapOf(
                "event" to "command",
                "cmd" to "stop",
                "seq" to command.sequence,
                "sentAtMs" to command.sentAtMs,
            )
            is RobotCommand.Unknown -> mapOf(
                "event" to "command",
                "cmd" to "unknown",
                "reason" to command.reason,
            )
        }
        emit(payload)
    }

    override fun onCaptureState(message: String) {
        emit(mapOf("event" to "state", "message" to message))
    }

    override fun onCaptureMetrics(metrics: CaptureController.Metrics) {
        emit(
            mapOf(
                "event" to "stats",
                "measuredFps" to metrics.measuredFps,
                "megabytesPerSecond" to metrics.megabytesPerSecond,
                "framesSent" to metrics.framesSent,
                "framesDropped" to metrics.framesDropped,
                "width" to metrics.width,
                "height" to metrics.height,
                "intrinsicsSource" to metrics.intrinsicsSource,
                "encodeMs" to metrics.encodeMs,
            ),
        )
    }

    private fun emit(payload: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(payload) }
    }
}
