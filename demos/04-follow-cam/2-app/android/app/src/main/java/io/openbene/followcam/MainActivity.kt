package io.openbene.followcam

import android.Manifest
import android.app.Activity
import android.app.Dialog
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import java.util.Locale

open class MainActivity : Activity() {
    protected open fun addTargetActions(strip: LinearLayout) = Unit
    private lateinit var textureView: TextureView
    private lateinit var controls: LinearLayout
    private lateinit var statusPill: TextView
    private lateinit var countdownText: TextView
    private lateinit var startPill: TextView
    private lateinit var connectPill: TextView
    private val targetPills = linkedMapOf<TargetClass, TextView>()

    protected lateinit var session: FollowSession
    private var destroyed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        hideSystemBars()
        setContentView(buildScreen())
        session = FollowSession(this, textureView, object : FollowSession.Listener {
            override fun onState(state: FollowUiState) = render(state)
        })
        requestPermissionsIfNeeded()
    }

    private fun buildScreen(): View {
        val root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        textureView = TextureView(this)
        root.addView(textureView, FrameLayout.LayoutParams(MATCH, MATCH))

        val tapCatcher = View(this).apply {
            isClickable = true
            setOnClickListener { session.toggleControls() }
        }
        root.addView(tapCatcher, FrameLayout.LayoutParams(MATCH, MATCH))

        countdownText = TextView(this).apply {
            setTextColor(0xE6FFFFFF.toInt())
            textSize = 132f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setShadowLayer(18f, 0f, 0f, Color.BLACK)
            gravity = Gravity.CENTER
            visibility = View.GONE
            isClickable = false
            isFocusable = false
        }
        root.addView(countdownText, FrameLayout.LayoutParams(MATCH, MATCH).apply { gravity = Gravity.CENTER })

        controls = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            visibility = View.GONE
        }
        statusPill = TextView(this).apply {
            setTextColor(0xD9FFFFFF.toInt())
            textSize = 12f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(14), dp(7), dp(14), dp(7))
            background = rounded(0x8C000000.toInt(), 18f)
            maxLines = 2
            gravity = Gravity.CENTER
            visibility = View.GONE
        }
        controls.addView(statusPill, LinearLayout.LayoutParams(WRAP, WRAP).apply {
            bottomMargin = dp(10)
        })

        val strip = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(7), dp(8), dp(7))
            background = rounded(0xB31A1A1A.toInt(), 30f)
        }
        for (target in TargetClass.entries) {
            val pill = pill(target.label) { session.setTarget(target) }
            targetPills[target] = pill
            strip.addView(pill)
        }
        addTargetActions(strip)
        startPill = pill("开始") {
            if (isFollowing() || pendingState) session.stopFollowing() else session.startFollowing()
        }
        strip.addView(startPill)
        connectPill = pill("连接") {
            session.showControls()
            session.reconnect()
        }
        strip.addView(connectPill)
        strip.addView(pill("设置") {
            session.showControls()
            showSettingsDialog()
        })
        controls.addView(strip, LinearLayout.LayoutParams(WRAP, WRAP))
        root.addView(controls, FrameLayout.LayoutParams(MATCH, WRAP).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            bottomMargin = dp(20)
        })
        return root
    }

    private var followingState = false
    private var pendingState = false

    private fun isFollowing(): Boolean = followingState

    protected fun pill(label: String, action: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            textSize = 14f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setTextColor(0xEBFFFFFF.toInt())
            setPadding(dp(15), dp(9), dp(15), dp(9))
            gravity = Gravity.CENTER
            background = rounded(0x1FFFFFFF, 22f)
            isClickable = true
            isFocusable = true
            setOnClickListener { action() }
            layoutParams = LinearLayout.LayoutParams(WRAP, WRAP).apply { marginStart = dp(6) }
        }

    private fun render(state: FollowUiState) {
        if (destroyed) return
        followingState = state.following
        pendingState = state.pending
        controls.visibility = if (state.controlsVisible) View.VISIBLE else View.GONE
        statusPill.text = state.status
        statusPill.visibility = if (state.controlsVisible && state.status.isNotEmpty()) View.VISIBLE else View.GONE

        countdownText.text = state.countdown?.let { String.format(Locale.US, "%d", it) }.orEmpty()
        countdownText.visibility = if (state.countdown != null) View.VISIBLE else View.GONE

        startPill.text = when {
            state.following -> "停止"
            state.pending -> "取消"
            else -> "开始"
        }
        stylePill(startPill, state.following, 0xFFFF5A52.toInt())
        connectPill.text = if (state.connected) shortName(state.robotName) else "连接"
        stylePill(connectPill, state.connected, 0xFF8CF2A6.toInt())
        for ((target, view) in targetPills) {
            stylePill(view, target == session.settings.target, Color.WHITE)
        }
    }

    private fun stylePill(view: TextView, active: Boolean, activeColor: Int) {
        view.background = rounded(if (active) activeColor else 0x1FFFFFFF, 22f)
        view.setTextColor(if (active) Color.BLACK else 0xEBFFFFFF.toInt())
    }

    private fun shortName(name: String): String {
        if (name.isEmpty() || name == "未连接") return "连接"
        return if (name.length <= 8) name else name.take(7) + "…"
    }

    private fun showSettingsDialog() {
        var draft = session.settings
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(24), dp(20), dp(24), dp(16))
            background = rounded(0xF21C1C1E.toInt(), 22f)
        }
        panel.addView(label("跟随设置", 19f, Color.WHITE, Typeface.BOLD))
        panel.addView(label("只保留拍摄需要的几项", 12f, 0x99FFFFFF.toInt(), Typeface.NORMAL).apply {
            setPadding(0, dp(3), 0, dp(10))
        })

        panel.addView(sliderRow(
            "前进 PWM", 40, 255, 10, draft.drivePwm,
        ) { value -> draft = draft.copy(drivePwm = value) })
        panel.addView(sliderRow(
            "转向 PWM", 40, 255, 10, draft.turnPwm,
        ) { value -> draft = draft.copy(turnPwm = value) })
        panel.addView(sliderRow(
            "置信度", 15, 80, 5, (draft.confidence * 100).toInt(),
            format = { String.format(Locale.US, "%.2f", it / 100f) },
        ) { value -> draft = draft.copy(confidence = value / 100f) })

        val mirrorRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(10), 0, dp(8))
        }
        mirrorRow.addView(label("左右反向", 14f, Color.WHITE, Typeface.NORMAL),
            LinearLayout.LayoutParams(0, WRAP, 1f))
        val mirrorSwitch = Switch(this).apply {
            isChecked = draft.mirrorSteering
            setOnCheckedChangeListener { _, checked -> draft = draft.copy(mirrorSteering = checked) }
        }
        mirrorRow.addView(mirrorSwitch)
        panel.addView(mirrorRow)

        panel.addView(label(
            "模型  ${session.modelName}\n" +
                "深度测距  不可用（Android 相机无场景深度）\n" +
                "底盘  ${session.robotName}",
            12f, 0xB3FFFFFF.toInt(), Typeface.NORMAL,
        ).apply { setPadding(0, dp(8), 0, dp(6)); setLineSpacing(0f, 1.25f) })
        panel.addView(label(
            "改速度会先停车，需要重新点「开始」。",
            11f, 0x80FFFFFF.toInt(), Typeface.NORMAL,
        ).apply { setPadding(0, 0, 0, dp(10)) })

        val done = TextView(this).apply {
            text = "完成"
            textSize = 15f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setTextColor(Color.BLACK)
            gravity = Gravity.CENTER
            setPadding(0, dp(11), 0, dp(11))
            background = rounded(Color.WHITE, 22f)
            isClickable = true
        }
        panel.addView(done, LinearLayout.LayoutParams(MATCH, WRAP))

        val dialog = Dialog(this)
        dialog.setContentView(panel)
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            setDimAmount(0.55f)
            setLayout((resources.displayMetrics.widthPixels * 0.72).toInt(), WRAP)
        }
        done.setOnClickListener {
            session.updateSettings(draft)
            dialog.dismiss()
        }
        dialog.setOnDismissListener { session.updateSettings(draft) }
        dialog.show()
    }

    private fun sliderRow(
        title: String,
        min: Int,
        max: Int,
        step: Int,
        value: Int,
        format: (Int) -> String = { it.toString() },
        onChange: (Int) -> Unit,
    ): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(8), 0, dp(4))
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        header.addView(label(title, 13f, 0xD9FFFFFF.toInt(), Typeface.NORMAL),
            LinearLayout.LayoutParams(0, WRAP, 1f))
        val valueView = label(format(value), 13f, Color.WHITE, Typeface.BOLD)
        header.addView(valueView)
        row.addView(header)
        val bar = SeekBar(this).apply {
            this.max = (max - min) / step
            progress = ((value - min) / step).coerceIn(0, this.max)
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar, progress: Int, fromUser: Boolean) {
                    val actual = min + progress * step
                    valueView.text = format(actual)
                    onChange(actual)
                }

                override fun onStartTrackingTouch(seekBar: SeekBar) = Unit
                override fun onStopTrackingTouch(seekBar: SeekBar) = Unit
            })
        }
        row.addView(bar, LinearLayout.LayoutParams(MATCH, WRAP))
        return row
    }

    private fun label(text: String, size: Float, color: Int, style: Int): TextView =
        TextView(this).apply {
            this.text = text
            textSize = size
            setTextColor(color)
            typeface = Typeface.create(Typeface.DEFAULT, style)
        }

    private fun rounded(color: Int, radiusDp: Float): GradientDrawable =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radiusDp.toInt()).toFloat()
        }

    private fun requestPermissionsIfNeeded() {
        val required = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.CAMERA, Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.CAMERA, Manifest.permission.ACCESS_FINE_LOCATION)
        }
        if (required.all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }) {
            session.start()
        } else {
            requestPermissions(required, REQUEST_PERMISSIONS)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_PERMISSIONS) return
        session.start()
        if (grantResults.isNotEmpty() && grantResults.any { it != PackageManager.PERMISSION_GRANTED }) {
            session.showStatus("有权限被拒绝；请在系统设置里允许相机和蓝牙。")
        }
    }

    override fun onResume() {
        super.onResume()
        hideSystemBars()
        if (::session.isInitialized) session.resume()
    }

    override fun onPause() {
        if (::session.isInitialized) session.pause()
        super.onPause()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (::session.isInitialized) session.onDisplayChanged()
    }

    override fun onDestroy() {
        destroyed = true
        if (::session.isInitialized) session.release()
        super.onDestroy()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    @Suppress("DEPRECATION")
    private fun hideSystemBars() {
        window.decorView.systemUiVisibility = (
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
            )
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    companion object {
        private const val MATCH = ViewGroup.LayoutParams.MATCH_PARENT
        private const val WRAP = ViewGroup.LayoutParams.WRAP_CONTENT
        private const val REQUEST_PERMISSIONS = 41
    }
}
