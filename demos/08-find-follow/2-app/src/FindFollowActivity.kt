package io.openbene.followcam

import android.app.AlertDialog
import android.content.Intent
import android.graphics.ImageDecoder
import android.widget.LinearLayout
import io.openbene.followcam.vision.Detector
import java.util.concurrent.Executors

class FindFollowActivity : MainActivity() {
    private val references = Executors.newSingleThreadExecutor()
    private var generation = 0
    private var confirmation: AlertDialog? = null

    override fun addTargetActions(strip: LinearLayout) {
        strip.addView(pill("选图") {
            generation++
            session.stopFollowing()
            runCatching {
                startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"), 8)
            }.onFailure { session.showStatus("无法打开选图器") }
        })
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 8 || resultCode != RESULT_OK) return
        val uri = data?.data ?: return
        val request = ++generation
        session.stopFollowing()
        session.showStatus("正在识别参考图")
        references.execute {
            val result = runCatching {
                val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { decoder, info, _ ->
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                    decoder.setTargetSampleSize(maxOf(1, maxOf(info.size.width, info.size.height) / 800))
                }
                try {
                    Detector(applicationContext).use { ReferenceTarget.select(it.detect(bitmap)) }
                } finally {
                    bitmap.recycle()
                }
            }
            runOnUiThread {
                if (isDestroyed || isFinishing || request != generation) return@runOnUiThread
                session.stopFollowing()
                val target = result.getOrNull()
                if (target == null) {
                    session.showStatus(if (result.isFailure) "图片读取或识别失败，请重选" else "未识别人、狗或猫，请重选或手动选类别")
                } else {
                    confirmation = AlertDialog.Builder(this)
                        .setTitle("识别为" + target.label)
                        .setMessage("将跟随画面中的同类目标。确认类别后，将相机对准目标并按开始。")
                        .setPositiveButton("使用此类别") { _, _ ->
                            session.stopFollowing()
                            session.setTarget(target)
                            session.showStatus("目标类别：" + target.label + "，按开始跟随")
                        }
                        .setNegativeButton("取消", null)
                        .show()
                }
            }
        }
    }

    override fun onPause() {
        generation++
        confirmation?.dismiss()
        super.onPause()
    }

    override fun onDestroy() {
        references.shutdown()
        super.onDestroy()
    }
}
