package io.openbene.followcam

import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.*
import org.junit.Assert.*
import org.junit.Test

class PairProtocolTest {
    @Test fun fourTimestampSampleRemovesRemoteProcessingTime() {
        val sample = ClockSample.from(100, 115, 125, 130)
        assertEquals(20L, sample.rtt)
        assertEquals(5L, sample.offset)
        assertEquals(sample, ClockSample.best(listOf(ClockSample(100, 0), sample)))
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsPoorClockQuality() { ClockSample.best(listOf(ClockSample(31_000_000, 0))) }

    @Test fun loopbackExchangesSchedulesAndSavedResults() {
        ServerSocket(0).use { server ->
            val pool = Executors.newSingleThreadExecutor()
            try {
                val slave = pool.submit<PairResult> {
                    server.accept().use { socket ->
                        PairProtocol { System.nanoTime() + 5_000_000_000L }
                            .run(socket, false, "123456", { true }) { plan ->
                                CompletableFuture.completedFuture(plan.deadlineNs)
                            }
                    }
                }
                val master = Socket("127.0.0.1", server.localPort).use { socket ->
                    PairProtocol().run(socket, true, "123456", { true }) { plan ->
                        CompletableFuture.completedFuture(plan.deadlineNs)
                    }
                }
                val other = slave.get(5, TimeUnit.SECONDS)
                assertEquals(master.plan.pairId, other.plan.pairId)
                assertEquals("A", master.plan.role)
                assertEquals("B", other.plan.role)
                assertEquals(0.0, master.deltaMs, .001)
            } finally { pool.shutdownNow() }
        }
    }

    @Test fun mismatchedSessionCodesFailBeforeArming() {
        ServerSocket(0).use { server ->
            val pool = Executors.newSingleThreadExecutor()
            try {
                val slave = pool.submit<Boolean> {
                    server.accept().use {
                        runCatching { PairProtocol().run(it, false, "654321", { true }) {
                            error("Should not arm")
                        } }.isFailure
                    }
                }
                Socket("127.0.0.1", server.localPort).use {
                    assertTrue(runCatching { PairProtocol().run(it, true, "123456", { true }) {
                        error("Should not arm")
                    } }.isFailure)
                }
                assertTrue(slave.get(5, TimeUnit.SECONDS))
            } finally { pool.shutdownNow() }
        }
    }

    @Test fun cameraFailureDoesNotReportPairedSuccess() {
        ServerSocket(0).use { server ->
            val pool = Executors.newSingleThreadExecutor()
            try {
                val slave = pool.submit<Boolean> {
                    server.accept().use {
                        runCatching { PairProtocol().run(it, false, "123456", { true }) { _ ->
                            CompletableFuture<Long>().apply { completeExceptionally(Exception("Camera failure")) }
                        } }.isFailure
                    }
                }
                Socket("127.0.0.1", server.localPort).use {
                    assertTrue(runCatching { PairProtocol().run(it, true, "123456", { true }) { plan ->
                        CompletableFuture.completedFuture(plan.deadlineNs)
                    } }.isFailure)
                }
                assertTrue(slave.get(5, TimeUnit.SECONDS))
            } finally { pool.shutdownNow() }
        }
    }
}
