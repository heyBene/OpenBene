package io.openbene.openbene_app.zenoh

import io.zenoh.Config
import io.zenoh.Session
import io.zenoh.Zenoh
import io.zenoh.bytes.ZBytes
import io.zenoh.keyexpr.intoKeyExpr
import io.zenoh.pubsub.Publisher
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicLong

class ZenohTransport(private val listener: Listener) : AutoCloseable {
    interface Listener {
        fun onState(connected: Boolean, message: String)
        fun onCommand(command: RobotCommand, raw: String)
    }

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val scheduler = Executors.newSingleThreadScheduledExecutor()
    private val publishers = ConcurrentHashMap<String, Publisher>()
    private val sequence = AtomicLong(0L)
    private val sentFrames = AtomicLong(0L)
    private val sentBytes = AtomicLong(0L)
    private val droppedFrames = AtomicLong(0L)

    @Volatile
    private var session: Session? = null
    @Volatile
    private var commandSubscriber: AutoCloseable? = null
    @Volatile
    private var heartbeat: ScheduledFuture<*>? = null
    @Volatile
    private var activeRobotId: String = "rtr520"
    @Volatile
    private var activePrefix: String = "openbene/rtr520"

    val sessionId: String = UUID.randomUUID().toString().lowercase()
    val isConnected: Boolean get() = session != null

    fun connect(rawEndpoint: String, robotId: String) {
        val endpoint = Protocol.normalizeEndpoint(rawEndpoint)
        if (endpoint == null) {
            listener.onState(false, "Endpoint 不能为空")
            return
        }
        val safeRobotId = Protocol.sanitizeRobotId(robotId)
        ioExecutor.execute {
            runCatching {
                closeSession(notify = false)
                Zenoh.initLogFromEnvOr("warn")
                val config = Config.fromJson5(
                    """
                    {
                      mode: "client",
                      connect: { endpoints: ["${escapeJson(endpoint)}"] },
                      scouting: { multicast: { enabled: false } }
                    }
                    """.trimIndent(),
                ).getOrThrow()
                val opened = Zenoh.open(config).getOrThrow()
                activeRobotId = safeRobotId
                activePrefix = Protocol.keyPrefix(safeRobotId)
                session = opened

                listOf("status", "sensors", "telemetry", "video", "frame", "session").forEach { suffix ->
                    val key = "$activePrefix/$suffix"
                    publishers[suffix] = opened.declarePublisher(key.intoKeyExpr().getOrThrow()).getOrThrow()
                }
                commandSubscriber = opened.declareSubscriber(
                    "$activePrefix/cmd".intoKeyExpr().getOrThrow(),
                    callback = { sample ->
                        val raw = sample.payload.tryToString().getOrElse { "<binary>" }
                        listener.onCommand(Protocol.parseCommand(raw), raw)
                    },
                ).getOrThrow()

                heartbeat?.cancel(false)
                heartbeat = scheduler.scheduleAtFixedRate(
                    { runCatching { publishHeartbeat() } },
                    0L,
                    2L,
                    TimeUnit.SECONDS,
                )
                listener.onState(true, "已连接 $endpoint ($activePrefix)")
            }.onFailure { error ->
                closeSession(notify = false)
                listener.onState(false, "连接失败：${error.message}")
            }
        }
    }

    fun publishHeartbeat() {
        publishJson("status", Protocol.encodeStatus(activeRobotId, true))
    }

    fun publishSensors(
        accelerometer: Triple<Double, Double, Double>?,
        gyroscope: Triple<Double, Double, Double>?,
        batteryLevel: Double?,
    ) {
        publishJson("sensors", Protocol.encodeSensors(accelerometer, gyroscope, batteryLevel))
    }

    fun publishTelemetry(voltage: Double, leftRpm: Double, rightRpm: Double) {
        // sonarCm is always null by product requirement (sonar disabled).
        publishJson("telemetry", Protocol.encodeTelemetry(voltage, leftRpm, rightRpm, sonarCm = null))
    }

    fun publishVideoFrame(jpeg: ByteArray, frameId: Long = sequence.incrementAndGet()) {
        val publisher = publishers["video"] ?: return
        val payload = Protocol.encodeVideoFrame(jpeg, frameId)
        try {
            publisher.put(ZBytes.from(payload)).getOrThrow()
            sentFrames.incrementAndGet()
            sentBytes.addAndGet(payload.size.toLong())
        } catch (error: Throwable) {
            droppedFrames.incrementAndGet()
            throw error
        }
    }

    fun publishCaptureFrame(frame: CaptureFrame, legacyVideo: Boolean = false) {
        val publisher = publishers["frame"] ?: error("Not connected")
        val payload = FrameCodec.encode(frame)
        try {
            publisher.put(ZBytes.from(payload)).getOrThrow()
            sentFrames.incrementAndGet()
            sentBytes.addAndGet(payload.size.toLong())
        } catch (error: Throwable) {
            droppedFrames.incrementAndGet()
            throw error
        }
        if (legacyVideo) {
            frame.rgbJpeg?.let { publishVideoFrame(it, frame.frameId) }
        }
    }

    fun publishSessionEvent(kind: SessionEvent) {
        publishJson("session", kind.toJson(activeRobotId, sessionId))
    }

    fun publishLoopbackDrive(left: Double, right: Double) {
        val seq = sequence.incrementAndGet()
        val raw = Protocol.encodeDrive(left, right, seq)
        listener.onCommand(Protocol.parseCommand(raw), raw)
    }

    fun publishLoopbackStop() {
        val seq = sequence.incrementAndGet()
        val raw = Protocol.encodeStop(seq)
        listener.onCommand(Protocol.parseCommand(raw), raw)
    }

    fun publishJson(suffix: String, json: String) {
        val publisher = publishers[suffix] ?: return
        val payload = json.toByteArray(Charsets.UTF_8)
        try {
            publisher.put(ZBytes.from(payload)).getOrThrow()
            sentFrames.incrementAndGet()
            sentBytes.addAndGet(payload.size.toLong())
        } catch (error: Throwable) {
            droppedFrames.incrementAndGet()
            throw error
        }
    }

    fun disconnect() {
        ioExecutor.execute { closeSession(notify = true) }
    }

    private fun closeSession(notify: Boolean) {
        heartbeat?.cancel(false)
        heartbeat = null
        runCatching {
            if (session != null) {
                publishJson("status", Protocol.encodeStatus(activeRobotId, false))
            }
        }
        runCatching { commandSubscriber?.close() }
        commandSubscriber = null
        publishers.values.forEach { runCatching { it.undeclare() } }
        publishers.clear()
        runCatching { session?.close() }
        session = null
        if (notify) listener.onState(false, "已断开")
    }

    override fun close() {
        runCatching { closeSession(notify = false) }
        scheduler.shutdownNow()
        ioExecutor.shutdownNow()
    }

    private fun escapeJson(value: String): String =
        value.replace("\\", "\\\\").replace("\"", "\\\"")
}
