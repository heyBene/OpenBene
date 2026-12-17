package io.openbene.followcam

import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.Socket
import java.util.UUID
import java.util.concurrent.CompletableFuture

data class ClockSample(val rtt: Long, val offset: Long) {
    companion object {
        fun from(t0: Long, t1: Long, t2: Long, t3: Long): ClockSample {
            val rtt = (t3 - t0) - (t2 - t1)
            require(t3 >= t0 && t2 >= t1 && rtt >= 0) { "Invalid clock sample" }
            return ClockSample(rtt, ((t1 - t0) + (t2 - t3)) / 2)
        }
        fun best(samples: List<ClockSample>): ClockSample {
            val best = samples.minBy { it.rtt }
            require(best.rtt <= 30_000_000L) { "RTT exceeds 30 ms" }
            return best
        }
    }
}

data class PairPlan(val pairId: String, val role: String, val deadlineNs: Long,
                    val offsetNs: Long, val rttNs: Long)
data class PairResult(val plan: PairPlan, val localNs: Long, val remoteNs: Long) {
    val deltaMs: Double get() =
        kotlin.math.abs(if (plan.role == "A") localNs - (remoteNs - plan.offsetNs)
            else (localNs - plan.offsetNs) - remoteNs) / 1_000_000.0
}

/** One bounded transaction. Both photos remain local, only timing/status cross the link. */
class PairProtocol(private val now: () -> Long = System::nanoTime) {
    fun run(socket: Socket, master: Boolean, code: String, valid: () -> Boolean,
            arm: (PairPlan) -> CompletableFuture<Long>): PairResult {
        require(code.matches(Regex("[0-9]{6}")))
        socket.soTimeout = 1500
        socket.tcpNoDelay = true
        val input = DataInputStream(socket.getInputStream())
        val output = DataOutputStream(socket.getOutputStream())
        output.writeUTF("OpenBenePhoto/1")
        output.writeUTF(code)
        check(input.readUTF() == "OpenBenePhoto/1" && input.readUTF() == code) { "Session code mismatch" }
        check(valid()) { "Cancelled" }
        val plan: PairPlan
        if (master) {
            val samples = List(10) {
                val t0 = now()
                output.writeByte(1)
                val t1 = input.readLong()
                val t2 = input.readLong()
                ClockSample.from(t0, t1, t2, now())
            }
            val sample = ClockSample.best(samples)
            val deadline = now() + 3_000_000_000L
            plan = PairPlan(UUID.randomUUID().toString(), "A", deadline, sample.offset, sample.rtt)
            output.writeUTF(plan.pairId)
            output.writeLong(deadline + sample.offset)
            output.writeLong(sample.offset)
            output.writeLong(sample.rtt)
        } else {
            repeat(10) {
                check(input.readByte().toInt() == 1)
                val t1 = now()
                output.writeLong(t1)
                output.writeLong(now())
            }
            val id = input.readUTF()
            require(id.length == 36)
            plan = PairPlan(id, "B", input.readLong(), input.readLong(), input.readLong())
        }
        require(plan.deadlineNs - now() in 300_000_000L..4_000_000_000L) { "Insufficient preparation time" }
        require(plan.rttNs in 0..30_000_000L)
        val captured = arm(plan)
        // The arm callback posts a local scheduled capture, then completes only after saving.
        output.writeBoolean(true)
        check(input.readBoolean()) { "Peer not ready" }
        while (valid() && now() < plan.deadlineNs + 10_000_000_000L) {
            val state = when {
                captured.isCompletedExceptionally -> 2
                captured.isDone -> 1
                else -> 0
            }
            val localTime = if (state == 1) captured.get() else 0L
            output.writeByte(state)
            output.writeLong(localTime)
            val remoteState = input.readByte().toInt()
            val remoteTime = input.readLong()
            require(remoteState in 0..2)
            check(state != 2 && remoteState != 2) { "One camera failed" }
            if (state == 1 && remoteState == 1) return PairResult(plan, localTime, remoteTime)
            Thread.sleep(100)
        }
        error("Cancelled or capture timeout")
    }
}
