package io.openbene.openbene_app

import android.view.KeyEvent
import android.view.MotionEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.openbene.openbene_app.gamepad.GamepadBridge
import io.openbene.openbene_app.vision.VisionArBridge
import io.openbene.openbene_app.zenoh.ZenohBridge

class MainActivity : FlutterActivity() {
    private var gamepadBridge: GamepadBridge? = null
    private var zenohBridge: ZenohBridge? = null
    private var visionArBridge: VisionArBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        gamepadBridge = GamepadBridge(this).also { it.attach(flutterEngine) }
        zenohBridge = ZenohBridge(this).also { it.attach(flutterEngine) }
        visionArBridge = VisionArBridge(this).also { it.attach(flutterEngine) }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (gamepadBridge?.handleKeyEvent(event) == true) return true
        return super.dispatchKeyEvent(event)
    }

    override fun onGenericMotionEvent(event: MotionEvent): Boolean {
        if (gamepadBridge?.handleMotionEvent(event) == true) return true
        return super.onGenericMotionEvent(event)
    }

    override fun onDestroy() {
        visionArBridge?.detach()
        zenohBridge?.detach()
        gamepadBridge?.detach()
        super.onDestroy()
    }
}
