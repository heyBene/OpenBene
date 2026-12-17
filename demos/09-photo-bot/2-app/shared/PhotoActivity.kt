package io.openbene.followcam

import android.app.Activity
import android.content.ContentValues
import android.graphics.Bitmap
import android.net.Uri
import android.os.Bundle
import android.provider.MediaStore
import android.view.*
import android.widget.*
import io.openbene.followcam.vision.*
import java.util.concurrent.Executors

/** Camera, bounded preview capture and MediaStore shared by 09 and 10. */
abstract class PhotoActivity : Activity(), CameraFeed.Listener {
    protected val preview by lazy { TextureView(this) }
    protected val status by lazy { TextView(this).apply { setTextColor(-1); textSize = 18f } }
    protected val bar by lazy { LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL } }
    private val camera by lazy { CameraFeed(this, preview, this) }
    protected val worker = Executors.newSingleThreadExecutor()
    @Volatile protected var active = false
    @Volatile private var lastFrameNs = 0L
    @Volatile protected var generation = 0

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContentView(FrameLayout(this).apply {
            addView(preview, FrameLayout.LayoutParams(-1, -1))
            addView(HorizontalScrollView(this@PhotoActivity).apply {
                setBackgroundColor(0xcc000000.toInt())
                addView(bar)
            }, FrameLayout.LayoutParams(-1, -2).apply { gravity = Gravity.BOTTOM })
            addView(status, FrameLayout.LayoutParams(-1, -2).apply { gravity = Gravity.TOP })
        })
        if (!allowed()) requestPermissions(arrayOf(android.Manifest.permission.CAMERA), 1)
    }

    protected fun button(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        setOnClickListener { action() }
        bar.addView(this)
    }

    protected fun snapshot(): Bitmap {
        check(active && preview.isAvailable && lastFrameNs != 0L &&
            System.nanoTime() - lastFrameNs < 1_000_000_000L) { "等待相机画面后重试" }
        val width = minOf(preview.width, 1280)
        val height = (width.toDouble() * preview.height / preview.width).toInt().coerceAtLeast(1)
        return checkNotNull(preview.getBitmap(width, height)) { "无法读取预览" }
    }

    protected fun current(id: Int) = active && generation == id
    protected open fun cancelWork() { generation++ }

    private fun allowed() = checkSelfPermission(android.Manifest.permission.CAMERA) == 0
    override fun onResume() {
        super.onResume()
        active = true
        if (allowed()) camera.start()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (allowed() && active) camera.start() else if (!allowed()) onError("请允许相机权限")
    }

    override fun onPause() {
        active = false
        cancelWork()
        lastFrameNs = 0
        camera.stop()
        super.onPause()
    }

    override fun onDestroy() {
        // Let an in-progress MediaStore write finish and release its image.
        worker.shutdown()
        super.onDestroy()
    }

    override fun onFrame(frame: YuvFrame) { lastFrameNs = System.nanoTime() }
    override fun onState(message: String) = Unit
    override fun onError(message: String) = runOnUiThread {
        lastFrameNs = 0
        cancelWork()
        status.text = message
    }

    protected fun show(message: String) = runOnUiThread {
        if (!isDestroyed) status.text = message
    }

    protected fun save(image: Bitmap, name: String): Uri {
        val row = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "$name.jpg")
            put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/OpenBene")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = checkNotNull(contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, row))
        try {
            checkNotNull(contentResolver.openOutputStream(uri)).use {
                check(image.compress(Bitmap.CompressFormat.JPEG, 95, it))
            }
            row.clear()
            row.put(MediaStore.Images.Media.IS_PENDING, 0)
            check(contentResolver.update(uri, row, null, null) == 1)
            return uri
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }
}
