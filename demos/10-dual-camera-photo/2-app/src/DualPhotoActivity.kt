package io.openbene.followcam

import android.os.Bundle
import android.widget.EditText
import java.io.File
import java.net.*
import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executors
import org.json.JSONObject

class DualPhotoActivity : PhotoActivity() {
    @Volatile private var server: ServerSocket? = null
    @Volatile private var connection: Socket? = null
    private val links = Executors.newSingleThreadExecutor()
    private var busy = false

    override fun cancelWork() {
        super.cancelWork()
        runCatching { server?.close() }
        runCatching { connection?.close() }
        busy = false
    }

    override fun onDestroy() {
        links.shutdown()
        super.onDestroy()
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val address = EditText(this).apply {
            hint = "副机 IPv4"; setTextColor(-1); setHintTextColor(-1); setSingleLine()
            minWidth = 250
        }
        val code = EditText(this).apply {
            hint = "双方相同的六位码"; setTextColor(-1); setHintTextColor(-1); setSingleLine()
            inputType = android.text.InputType.TYPE_CLASS_NUMBER
            setText((100000..999999).random().toString())
        }
        bar.addView(address)
        bar.addView(code)
        button("副机等待") { begin(null, code.text.toString()) }
        button("主机拍摄") { begin(address.text.toString().trim(), code.text.toString()) }
        button("取消") { cancelWork(); status.text = "已取消，本机停止后续拍摄" }
        status.text = "副机等待，主机填写副机 IP 与六位码"
    }

    private fun begin(host: String?, code: String) {
        if (busy) return
        if (!code.matches(Regex("[0-9]{6}")) ||
            (host != null && !android.util.Patterns.IP_ADDRESS.matcher(host).matches())) {
            status.text = "检查副机 IP 和六位码"; return
        }
        runCatching { snapshot().recycle() }.onFailure { status.text = it.message }.getOrNull() ?: return
        busy = true
        val id = ++generation
        status.text = if (host == null) "等待主机，30 秒后超时" else "配对与时钟同步中"
        links.execute {
            try {
                val socket = if (host == null) ServerSocket().use { listener ->
                    server = listener
                    listener.reuseAddress = true
                    listener.bind(InetSocketAddress(39810))
                    listener.soTimeout = 30000
                    check(current(id))
                    listener.accept()
                } else Socket()
                socket.use {
                    connection = it
                    check(current(id))
                    if (host != null) it.connect(InetSocketAddress(host, 39810), 3000)
                    val result = PairProtocol().run(it, host != null, code, { current(id) }) { plan ->
                        schedule(id, plan)
                    }
                    updateRecord(result)
                    runOnUiThread {
                        if (current(id)) {
                            busy = false
                            status.text = "双方已保存，取帧估计差 " + "%.1f".format(result.deltaMs) + " ms"
                        }
                    }
                }
            } catch (e: Exception) {
                runOnUiThread {
                    if (current(id)) {
                        // Invalidate a capture that may already have been posted.
                        cancelWork()
                        status.text = "双拍未确认：" + (e.message ?: "连接失败") + "，已保存照片保留"
                    }
                }
            }
        }
    }

    private fun schedule(id: Int, plan: PairPlan): CompletableFuture<Long> {
        val completion = CompletableFuture<Long>()
        runOnUiThread {
            if (!current(id)) { completion.completeExceptionally(IllegalStateException("Cancelled")); return@runOnUiThread }
            status.text = "已就绪，约三秒后拍摄"
            val delay = ((plan.deadlineNs - System.nanoTime()) / 1_000_000).coerceAtLeast(0)
            preview.postDelayed({
                if (!current(id)) {
                    completion.completeExceptionally(IllegalStateException("Cancelled"))
                } else {
                    runCatching { snapshot() }.fold({ image ->
                        val sampled = System.nanoTime()
                        worker.execute {
                            try {
                                check(current(id))
                                val uri = save(image, plan.pairId + "_" + plan.role)
                                writeRecord(plan, sampled, uri.toString())
                                completion.complete(sampled)
                            } catch (e: Exception) { completion.completeExceptionally(e) }
                            finally { image.recycle() }
                        }
                    }, { completion.completeExceptionally(it) })
                }
            }, delay)
        }
        return completion
    }

    private fun record(plan: PairPlan) = File(filesDir, "pairs/${plan.pairId}_${plan.role}.json")

    private fun writeRecord(plan: PairPlan, sampled: Long, uri: String) {
        val file = record(plan)
        file.parentFile!!.mkdirs()
        file.writeText(JSONObject().put("pairId", plan.pairId).put("role", plan.role)
            .put("deadlineNs", plan.deadlineNs).put("sampledNs", sampled)
            .put("offsetNs", plan.offsetNs).put("rttNs", plan.rttNs)
            .put("galleryUri", uri).put("source", "preview")
            .put("status", "local_only").toString(2))
    }

    private fun updateRecord(result: PairResult) {
        val file = record(result.plan)
        val json = JSONObject(file.readText()).put("remoteSampledNs", result.remoteNs)
            .put("estimatedDeltaMs", result.deltaMs)
            .put("status", if (result.deltaMs <= 150) "both_saved" else "timing_outside_150ms")
        file.writeText(json.toString(2))
    }
}
