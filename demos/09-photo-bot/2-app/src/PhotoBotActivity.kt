package io.openbene.followcam

import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Bundle
import android.widget.NumberPicker
import io.openbene.followcam.vision.Detector
import org.json.JSONObject
import java.io.File
import java.util.UUID

class PhotoBotActivity : PhotoActivity() {
    private var busy = false
    private var saved: Uri? = null

    override fun cancelWork() {
        super.cancelWork()
        busy = false
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val count = NumberPicker(this).apply { minValue = 1; maxValue = 5; value = 2 }
        bar.addView(count)
        button("合影") {
            if (!busy) {
                busy = true
                checkAndCapture(++generation, count.value, 3, emptyList())
            }
        }
        button("取消") { cancelWork(); status.text = "已取消" }
        button("查看成片") {
            saved?.let { uri ->
                runCatching { startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "image/jpeg")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)) }
                    .onFailure { status.text = "请在系统相册查看 Pictures/OpenBene" }
            }
        }
        status.text = "选择人数，将所有人完整放入画面，再点合影"
    }

    private fun release(frames: List<Bitmap>) = frames.forEach { it.recycle() }

    private fun checkAndCapture(id: Int, people: Int, seconds: Int, frames: List<Bitmap>) {
        if (!current(id)) { release(frames); return }
        val image = runCatching { snapshot() }.getOrElse {
            release(frames); cancelWork(); status.text = it.message; return
        }
        worker.execute {
            var ready = false
            val error = runCatching {
                ready = Detector(applicationContext).use { PhotoPolicy.groupReady(it.detect(image), people) }
            }.exceptionOrNull()
            runOnUiThread {
                if (!current(id)) { release(frames + image); return@runOnUiThread }
                if (error != null || !ready) {
                    release(frames + image)
                    busy = false
                    status.text = if (error != null) "检测失败，请重试" else "人数不足或贴近边缘，请调整后重拍"
                } else if (seconds > 0) {
                    image.recycle()
                    status.text = "$seconds"
                    preview.postDelayed({ checkAndCapture(id, people, seconds - 1, frames) }, 1000)
                } else {
                    val burst = frames + image
                    status.text = "连拍 ${burst.size}/3"
                    if (burst.size < 3) preview.postDelayed({ checkAndCapture(id, people, 0, burst) }, 250)
                    else finishBurst(id, burst)
                }
            }
        }
    }

    private fun score(image: Bitmap): Double {
        val small = Bitmap.createScaledBitmap(image, 320, 180, true)
        try {
            val pixels = IntArray(320 * 180)
            small.getPixels(pixels, 0, 320, 0, 0, 320, 180)
            return PhotoPolicy.sharpness(pixels.map { pixel ->
                (77 * (pixel shr 16 and 255) + 150 * (pixel shr 8 and 255) + 29 * (pixel and 255)) shr 8
            }.toIntArray(), 320, 180)
        } finally { if (small !== image) small.recycle() }
    }

    private fun finishBurst(id: Int, frames: List<Bitmap>) {
        status.text = "正在选片和保存"
        worker.execute {
            val result = runCatching {
                check(current(id)) { "已取消" }
                val scores = frames.map { score(it) }
                val best = scores.indices.maxBy { scores[it] }
                val name = "Group_" + UUID.randomUUID()
                val folder = File(filesDir, "bursts/$name").apply { mkdirs() }
                frames.forEachIndexed { index, bitmap ->
                    check(current(id)) { "已取消" }
                    File(folder, "$index.jpg").outputStream().use { check(bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it)) }
                }
                check(current(id)) { "已取消" }
                val uri = save(frames[best], name)
                File(folder, "selection.json").writeText(JSONObject()
                    .put("bestIndex", best).put("scores", org.json.JSONArray(scores))
                    .put("galleryUri", uri.toString()).put("source", "preview").toString(2))
                uri
            }
            release(frames)
            runOnUiThread {
                if (!current(id)) return@runOnUiThread
                busy = false
                result.fold({ saved = it; status.text = "已保存最佳帧，可点查看成片" },
                    { status.text = "保存失败：" + it.message })
            }
        }
    }
}
