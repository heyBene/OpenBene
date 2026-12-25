package io.openbene.openbene_app.gamepad

import android.content.Context
import android.hardware.input.InputManager
import android.os.Handler
import android.os.Looper
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Physical gamepad bridge on `io.openbene.app/gamepad/` channels, adapted from
 * `demos/03-robot-app/2-app/.../GamepadInputBridge.kt`.
 */
class GamepadBridge(private val context: Context) :
    EventChannel.StreamHandler,
    MethodChannel.MethodCallHandler,
    InputManager.InputDeviceListener {

    companion object {
        private const val EVENT_CHANNEL = "io.openbene.app/gamepad/events"
        private const val METHOD_CHANNEL = "io.openbene.app/gamepad/methods"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val inputManager = context.getSystemService(Context.INPUT_SERVICE) as? InputManager

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    fun attach(flutterEngine: FlutterEngine) {
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(this)
        inputManager?.registerInputDeviceListener(this, mainHandler)
    }

    fun detach() {
        inputManager?.unregisterInputDeviceListener(this)
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasConnectedController" -> result.success(connectedDevices().isNotEmpty())
            "connectedControllerNames" -> result.success(connectedDevices().map { it.name })
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        emitConnectionState()
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onInputDeviceAdded(deviceId: Int) = emitConnectionState()
    override fun onInputDeviceRemoved(deviceId: Int) = emitConnectionState()
    override fun onInputDeviceChanged(deviceId: Int) = emitConnectionState()

    fun handleKeyEvent(event: KeyEvent): Boolean {
        if (!isGamepadEvent(event.source) && !isLikelyControllerButton(event)) return false
        emit(
            mapOf(
                "event" to "button",
                "button" to keyCodeName(event.keyCode),
                "pressed" to (event.action == KeyEvent.ACTION_DOWN),
                "repeat" to event.repeatCount,
                "deviceId" to event.deviceId,
            ),
        )
        return true
    }

    fun handleMotionEvent(event: MotionEvent): Boolean {
        if (!isGamepadEvent(event.source)) return false
        val device = event.device
        val axes = linkedMapOf<String, Double>()

        fun addAxis(name: String, axis: Int) {
            val value = getCenteredAxis(event, device, axis)
            if (value != null) axes[name] = value.toDouble()
        }

        addAxis("lx", MotionEvent.AXIS_X)
        addAxis("ly", MotionEvent.AXIS_Y)
        addAxis("rx", MotionEvent.AXIS_Z)
        addAxis("ry", MotionEvent.AXIS_RZ)
        addAxis("hatX", MotionEvent.AXIS_HAT_X)
        addAxis("hatY", MotionEvent.AXIS_HAT_Y)
        addAxis("rxAlt", MotionEvent.AXIS_RX)
        addAxis("ryAlt", MotionEvent.AXIS_RY)
        addAxis("lt", MotionEvent.AXIS_LTRIGGER)
        addAxis("rt", MotionEvent.AXIS_RTRIGGER)
        addAxis("brake", MotionEvent.AXIS_BRAKE)
        addAxis("gas", MotionEvent.AXIS_GAS)

        if (axes.isEmpty()) return false
        emit(
            mapOf(
                "event" to "axes",
                "deviceId" to event.deviceId,
                "timestampMs" to event.eventTime,
                "axes" to axes,
            ),
        )
        return true
    }

    private fun connectedDevices(): List<InputDevice> =
        InputDevice.getDeviceIds().toList().mapNotNull { id ->
            InputDevice.getDevice(id)?.takeIf(::isControllerDevice)
        }

    private fun emitConnectionState() {
        val devices = connectedDevices()
        emit(
            mapOf(
                "event" to "connection",
                "connected" to devices.isNotEmpty(),
                "names" to devices.map { it.name },
            ),
        )
    }

    private fun emit(payload: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(payload) }
    }

    private fun isGamepadEvent(source: Int): Boolean {
        val hasJoystick = (source and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK
        val hasGamepad = (source and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD
        return hasJoystick || hasGamepad
    }

    private fun isLikelyControllerButton(event: KeyEvent): Boolean {
        val device = event.device ?: return false
        if (device.keyboardType == InputDevice.KEYBOARD_TYPE_ALPHABETIC) return false
        if (isControllerDevice(device)) return true
        if (device.sources and InputDevice.SOURCE_DPAD == InputDevice.SOURCE_DPAD) return true
        return when (event.keyCode) {
            KeyEvent.KEYCODE_DPAD_UP,
            KeyEvent.KEYCODE_DPAD_DOWN,
            KeyEvent.KEYCODE_DPAD_LEFT,
            KeyEvent.KEYCODE_DPAD_RIGHT,
            KeyEvent.KEYCODE_BUTTON_A,
            KeyEvent.KEYCODE_BUTTON_B,
            KeyEvent.KEYCODE_BUTTON_X,
            KeyEvent.KEYCODE_BUTTON_Y,
            KeyEvent.KEYCODE_BUTTON_L1,
            KeyEvent.KEYCODE_BUTTON_R1,
            KeyEvent.KEYCODE_BUTTON_L2,
            KeyEvent.KEYCODE_BUTTON_R2,
            KeyEvent.KEYCODE_BUTTON_START,
            KeyEvent.KEYCODE_BUTTON_SELECT,
            KeyEvent.KEYCODE_BUTTON_MODE,
            KeyEvent.KEYCODE_BUTTON_THUMBL,
            KeyEvent.KEYCODE_BUTTON_THUMBR,
            -> true
            else -> false
        }
    }

    private fun isControllerDevice(device: InputDevice): Boolean {
        val sources = device.sources
        val hasJoystick = (sources and InputDevice.SOURCE_JOYSTICK) == InputDevice.SOURCE_JOYSTICK
        val hasGamepad = (sources and InputDevice.SOURCE_GAMEPAD) == InputDevice.SOURCE_GAMEPAD
        val hasDpad = (sources and InputDevice.SOURCE_DPAD) == InputDevice.SOURCE_DPAD
        return hasJoystick || hasGamepad || hasDpad
    }

    private fun getCenteredAxis(event: MotionEvent, device: InputDevice?, axis: Int): Float? {
        val d = device ?: return null
        val range = d.getMotionRange(axis, event.source) ?: return null
        val value = event.getAxisValue(axis)
        return if (kotlin.math.abs(value) <= range.flat) 0f else value
    }

    private fun keyCodeName(code: Int): String = when (code) {
        KeyEvent.KEYCODE_BUTTON_START -> "start"
        KeyEvent.KEYCODE_BUTTON_SELECT -> "select"
        KeyEvent.KEYCODE_BUTTON_MODE -> "mode"
        KeyEvent.KEYCODE_BUTTON_A -> "a"
        KeyEvent.KEYCODE_BUTTON_B -> "b"
        KeyEvent.KEYCODE_BUTTON_X -> "x"
        KeyEvent.KEYCODE_BUTTON_Y -> "y"
        KeyEvent.KEYCODE_BUTTON_L1 -> "l1"
        KeyEvent.KEYCODE_BUTTON_R1 -> "r1"
        KeyEvent.KEYCODE_BUTTON_L2 -> "l2"
        KeyEvent.KEYCODE_BUTTON_R2 -> "r2"
        KeyEvent.KEYCODE_DPAD_UP -> "dpad_up"
        KeyEvent.KEYCODE_DPAD_DOWN -> "dpad_down"
        KeyEvent.KEYCODE_DPAD_LEFT -> "dpad_left"
        KeyEvent.KEYCODE_DPAD_RIGHT -> "dpad_right"
        else -> "key_$code"
    }
}
