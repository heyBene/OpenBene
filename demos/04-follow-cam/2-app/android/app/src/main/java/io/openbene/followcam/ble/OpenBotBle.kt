package io.openbene.followcam.ble

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.openbene.followcam.follow.RobotLink
import java.util.UUID
import java.util.concurrent.ConcurrentLinkedQueue
import kotlin.math.roundToInt

/**
 * OpenBot chassis link. Same service/characteristics and `c<left>,<right>\n`
 * frames as the iOS app; auto-connects to the first OpenBot it sees.
 *
 * The activity requests CAMERA/BLUETOOTH_* before starting the link; every
 * radio call below is additionally wrapped in runCatching so a revoked
 * permission turns into a status message instead of a crash.
 */
@SuppressLint("MissingPermission")
class OpenBotBle(
    private val context: Context,
    private val listener: Listener,
) : RobotLink {
    interface Listener {
        fun onLink(connected: Boolean, name: String, message: String)
        fun onBumper(id: String)
    }

    private val handler = Handler(Looper.getMainLooper())
    private val queue = ConcurrentLinkedQueue<ByteArray>()
    private val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
    private val adapter: BluetoothAdapter? get() = manager?.adapter

    private var gatt: BluetoothGatt? = null
    private var writer: BluetoothGattCharacteristic? = null
    private var notifier: BluetoothGattCharacteristic? = null
    private var writing = false
    private var connecting = false
    private var lastDriveAt = 0L
    private var lastStopAt = 0L
    private var lastDrive = 0 to 0
    private var closed = false
    private var autoReconnect = true

    @Volatile
    var connected = false
        private set
    @Volatile
    var deviceName = "未连接"
        private set
    @Volatile
    var scanning = false
        private set
    @Volatile
    override var bumper: String? = null
        private set

    fun clearBumper() {
        bumper = null
    }

    /** BLE callbacks arrive on binder threads; the UI only ever hears from main. */
    private fun notifyLink(connected: Boolean, name: String, message: String) {
        handler.post { listener.onLink(connected, name, message) }
    }

    private val heartbeat = object : Runnable {
        override fun run() {
            if (!closed && connected) {
                send("h750\n")
                handler.postDelayed(this, 250L)
            }
        }
    }

    private val watchdog = object : Runnable {
        override fun run() {
            if (connected && lastDrive != (0 to 0) && SystemClock.elapsedRealtime() - lastDriveAt > 1500L) {
                stop()
            }
            if (!closed && connected) handler.postDelayed(this, 300L)
        }
    }

    private val reconnect = object : Runnable {
        override fun run() {
            if (!closed && autoReconnect && !connected) startScanning()
        }
    }

    fun setForeground(foreground: Boolean) {
        autoReconnect = foreground
        if (foreground) {
            if (!closed && !connected) startScanning()
        } else {
            stopScanning()
            handler.removeCallbacks(reconnect)
        }
    }

    fun startScanning() {
        val adapter = adapter
        val enabled = runCatching { adapter?.isEnabled == true }.getOrDefault(false)
        if (adapter == null || !enabled) {
            notifyLink(false, "未连接", "蓝牙不可用或未开启")
            return
        }
        if (connected || scanning) return
        val scanner = runCatching { adapter.bluetoothLeScanner }.getOrNull()
        if (scanner == null) {
            notifyLink(false, deviceName, "此设备不支持 BLE 扫描")
            return
        }
        scanning = true
        notifyLink(false, deviceName, "正在扫描 OpenBot…")
        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()
        runCatching { scanner.startScan(null, settings, scanCallback) }
            .onFailure {
                scanning = false
                notifyLink(false, deviceName, "扫描失败：${it.message}")
            }
    }

    fun stopScanning() {
        runCatching { adapter?.bluetoothLeScanner?.stopScan(scanCallback) }
        scanning = false
    }

    fun reconnect() {
        stopScanning()
        handler.removeCallbacks(reconnect)
        closeGatt()
        connected = false
        connecting = false
        deviceName = "未连接"
        notifyLink(false, deviceName, "已断开，重新扫描")
        handler.postDelayed(reconnect, 300L)
    }

    @SuppressLint("MissingPermission")
    private fun connect(device: BluetoothDevice, name: String) {
        if (connecting) return
        stopScanning()
        closeGatt()
        connecting = true
        deviceName = name
        notifyLink(false, name, "正在连接 $name…")
        runCatching {
            gatt = device.connectGatt(context, false, gattCallback, TRANSPORT_LE)
        }.onFailure {
            notifyLink(false, name, "连接失败：${it.message}")
            connecting = false
            scheduleRescan()
        }
        if (gatt == null) {
            connecting = false
            notifyLink(false, name, "连接失败：系统未建立 GATT")
            scheduleRescan()
        }
    }

    override fun drive(left: Double, right: Double) {
        if (!connected) return
        val now = SystemClock.elapsedRealtime()
        if (now - lastDriveAt < 40L) return
        lastDriveAt = now
        val leftPwm = (left.coerceIn(-1.0, 1.0) * MAX_PWM).roundToInt()
        val rightPwm = (right.coerceIn(-1.0, 1.0) * MAX_PWM).roundToInt()
        lastDrive = leftPwm to rightPwm
        if (lastDrive == (0 to 0)) return
        send("c$leftPwm,$rightPwm\n")
    }

    override fun stop() {
        if (!connected) return
        val now = SystemClock.elapsedRealtime()
        if (lastDrive == (0 to 0) && now - lastStopAt < 250L) return
        lastStopAt = now
        lastDriveAt = now
        lastDrive = 0 to 0
        send("c0,0\n")
    }

    fun close() {
        closed = true
        handler.removeCallbacksAndMessages(null)
        stop()
        stopScanning()
        closeGatt()
        connected = false
        connecting = false
        notifyLink(false, deviceName, "蓝牙已关闭")
    }

    private fun closeGatt() {
        handler.removeCallbacks(heartbeat)
        handler.removeCallbacks(watchdog)
        queue.clear()
        writing = false
        writer = null
        notifier = null
        runCatching { gatt?.disconnect() }
        runCatching { gatt?.close() }
        gatt = null
    }

    private fun scheduleRescan() {
        if (closed || !autoReconnect) return
        handler.removeCallbacks(reconnect)
        handler.postDelayed(reconnect, 1500L)
    }

    private fun send(command: String) {
        if (!connected || writer == null) return
        OpenBotFrames.chunks(command).forEach { queue.add(it) }
        drain()
    }

    private fun drain() {
        if (writing) return
        val active = gatt ?: return
        val characteristic = writer ?: return
        val next = queue.poll() ?: return
        writing = true
        runCatching {
            @Suppress("DEPRECATION")
            characteristic.writeType = if (
                characteristic.properties and BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE != 0
            ) {
                BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
            } else {
                BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
            }
            @Suppress("DEPRECATION")
            characteristic.value = next
            @Suppress("DEPRECATION")
            val started = active.writeCharacteristic(characteristic)
            if (!started) {
                writing = false
                queue.clear()
            }
        }.onFailure {
            writing = false
            queue.clear()
        }
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            if (connected) return
            val name = runCatching { result.device.name.orEmpty() }.getOrDefault("")
            val advertised = result.scanRecord?.deviceName.orEmpty()
            val services = result.scanRecord?.serviceUuids?.map { it.uuid }.orEmpty()
            val matches = services.contains(OpenBotFrames.SERVICE_UUID) ||
                OpenBotFrames.isOpenBotName(name) || OpenBotFrames.isOpenBotName(advertised)
            if (!matches) return
            val label = advertised.ifBlank { name }.ifBlank { "OpenBot" }
            connect(result.device, label)
        }

        override fun onScanFailed(errorCode: Int) {
            scanning = false
            notifyLink(false, deviceName, "扫描失败，错误 $errorCode")
            scheduleRescan()
        }
    }

    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(active: BluetoothGatt, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                connecting = false
                notifyLink(false, deviceName, "已连接 $deviceName，发现服务…")
                runCatching { active.discoverServices() }
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                connected = false
                connecting = false
                writer = null
                notifier = null
                writing = false
                queue.clear()
                handler.removeCallbacks(heartbeat)
                handler.removeCallbacks(watchdog)
                notifyLink(false, deviceName, "底盘连接已断开")
                scheduleRescan()
            }
        }

        override fun onServicesDiscovered(active: BluetoothGatt, status: Int) {
            val service = active.getService(OpenBotFrames.SERVICE_UUID)
            if (service == null) {
                notifyLink(false, deviceName, "未找到 OpenBot 服务")
                active.disconnect()
                return
            }
            val writable = service.characteristics.firstOrNull { it.uuid == OpenBotFrames.RX_UUID }
                ?: service.characteristics.firstOrNull {
                    it.properties and (
                        BluetoothGattCharacteristic.PROPERTY_WRITE or
                            BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE
                        ) != 0
                }
            if (writable == null) {
                notifyLink(false, deviceName, "未找到可写特征")
                active.disconnect()
                return
            }
            writer = writable
            notifier = service.characteristics.firstOrNull { it.uuid == OpenBotFrames.TX_UUID }
            notifier?.let { characteristic ->
                runCatching { active.setCharacteristicNotification(characteristic, true) }
                val descriptor = characteristic.getDescriptor(CCCD_UUID)
                if (descriptor != null) {
                    runCatching {
                        @Suppress("DEPRECATION")
                        descriptor.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                        @Suppress("DEPRECATION")
                        writing = true
                        if (!active.writeDescriptor(descriptor)) writing = false
                    }.onFailure { writing = false }
                }
            }
            connected = true
            lastDriveAt = SystemClock.elapsedRealtime()
            notifyLink(true, deviceName, "底盘已就绪")
            send("f\nv500\nw250\nh750\n")
            handler.removeCallbacks(heartbeat)
            handler.post(heartbeat)
            handler.removeCallbacks(watchdog)
            handler.post(watchdog)
        }

        override fun onCharacteristicWrite(
            active: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            status: Int,
        ) {
            writing = false
            drain()
        }

        override fun onDescriptorWrite(
            active: BluetoothGatt,
            descriptor: BluetoothGattDescriptor,
            status: Int,
        ) {
            writing = false
            drain()
        }

        @Deprecated("Still delivered on Android 11–15")
        override fun onCharacteristicChanged(
            active: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            @Suppress("DEPRECATION")
            val value = characteristic.value ?: return
            ingest(String(value, Charsets.UTF_8))
        }

        override fun onCharacteristicChanged(
            active: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            ingest(String(value, Charsets.UTF_8))
        }
    }

    private fun ingest(raw: String) {
        for (line in raw.replace("\u0000", "").split('\n', '\r')) {
            val text = line.trim()
            if (text.length < 2) continue
            if (text.first() == 'b') {
                val id = text.drop(1)
                bumper = id
                handler.post { listener.onBumper(id) }
            }
        }
    }

    companion object {
        private const val TRANSPORT_LE = 2
        private const val MAX_PWM = 255
        private val CCCD_UUID: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }
}

/** Wire helpers, pure so they can be unit tested. */
object OpenBotFrames {
    val SERVICE_UUID: UUID = UUID.fromString("61653dc3-4021-4d1e-ba83-8b4eec61d613")
    val RX_UUID: UUID = UUID.fromString("06386c14-86ea-4d71-811c-48f97c58f8c9")
    val TX_UUID: UUID = UUID.fromString("9bf1103b-834c-47cf-b149-c9e4bcf778a7")
    const val CHUNK_BYTES = 20

    fun control(left: Int, right: Int): String = "c$left,$right\n"

    fun chunks(command: String): List<ByteArray> =
        command.toByteArray(Charsets.UTF_8).asList().chunked(CHUNK_BYTES).map { it.toByteArray() }

    fun isOpenBotName(name: String): Boolean {
        val lowered = name.lowercase()
        return lowered.contains("openbot") || lowered.contains("rtr_520") || lowered.contains("rtr 520")
    }
}
