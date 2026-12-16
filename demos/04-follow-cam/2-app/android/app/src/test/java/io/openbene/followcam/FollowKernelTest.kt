package io.openbene.followcam

import io.openbene.followcam.follow.FollowExecutor
import io.openbene.followcam.follow.FollowTestOptions
import io.openbene.followcam.follow.ObjectFollowSteering
import io.openbene.followcam.follow.PersonBox
import io.openbene.followcam.follow.PersonTargetTracker
import io.openbene.followcam.follow.PwmSettings
import io.openbene.followcam.follow.RobotLink
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FollowKernelTest {
    private class FakeLink : RobotLink {
        override var bumper: String? = null
        val drives = mutableListOf<Pair<Double, Double>>()
        var stops = 0

        override fun drive(left: Double, right: Double) {
            drives += left to right
        }

        override fun stop() {
            stops += 1
        }
    }

    private val pwm = PwmSettings(drivePwm = 160, leftTurnPwm = 160, rightTurnPwm = 160)
    private val centred = PersonBox(centreX = 0.5, centreY = 0.5, width = 0.3, height = 0.5)

    private fun executor(link: FakeLink): FollowExecutor {
        val executor = FollowExecutor(link, pwm)
        executor.applyOptions(FollowTestOptions().apply {
            stopWhenNear = false
            pauseBeforeReversal = true
        })
        return executor
    }

    @Test
    fun trackerPicksLargestFirstAndKeepsAssociating() {
        val tracker = PersonTargetTracker()
        val small = PersonBox(0.2, 0.5, 0.1, 0.2)
        val large = PersonBox(0.8, 0.5, 0.3, 0.6)
        val first = tracker.update(listOf(small, large), 1.0)
        assertEquals(large.centreX, first?.centreX ?: -1.0, 1e-9)
        assertEquals(large, tracker.matchedBox)

        val nearby = PersonBox(0.81, 0.5, 0.3, 0.6)
        val movedAway = PersonBox(0.1, 0.5, 0.5, 0.8)
        val second = tracker.update(listOf(movedAway, nearby), 1.1)
        assertNotNull(second)
        assertEquals(nearby, tracker.matchedBox)
        assertNull(tracker.update(emptyList(), 1.2))
    }

    @Test
    fun steeringTurnsTowardTargetOnTheRight() {
        val steering = ObjectFollowSteering()
        val right = PersonBox(0.70, 0.5, 0.2, 0.4)
        var command = steering.command(right, pwm, 0.0, holdForward = false)
        for (i in 1..6) {
            command = steering.command(right, pwm, i * 0.05, holdForward = false)
        }
        assertEquals("forward arc", command.action)
        assertTrue(command.left > command.right)
        assertTrue(command.left <= 160.0 / 255.0 + 1e-9)
    }

    @Test
    fun steeringReversesForTargetOnTheLeft() {
        val steering = ObjectFollowSteering()
        val left = PersonBox(0.30, 0.5, 0.2, 0.4)
        var command = steering.command(left, pwm, 0.0, holdForward = false)
        for (i in 1..6) {
            command = steering.command(left, pwm, i * 0.05, holdForward = false)
        }
        assertTrue(command.right > command.left)
    }

    @Test
    fun countdownNeedsFreshTargetThenDrivesForward() {
        val link = FakeLink()
        val executor = executor(link)
        executor.observe(listOf(centred), 1.00)
        executor.requestStart(nowS = 1.00, delayS = 3.0)
        assertEquals("start", executor.pending)

        executor.tick(nowS = 2.00, trackingNormal = true, linkAvailable = true)
        assertFalse(executor.active)
        assertTrue(link.drives.all { it.first == 0.0 && it.second == 0.0 })

        // Detections during the countdown keep the target fresh.
        executor.observe(listOf(centred), 3.90)
        executor.tick(nowS = 4.01, trackingNormal = true, linkAvailable = true)
        assertTrue(executor.active)
        assertNull(executor.pending)
        val (left, right) = link.drives.last()
        assertEquals(160.0 / 255.0, left, 1e-6)
        assertEquals(160.0 / 255.0, right, 1e-6)
    }

    @Test
    fun countdownWithoutTargetDoesNotStart() {
        val link = FakeLink()
        val executor = executor(link)
        executor.observe(listOf(centred), 0.5)
        executor.requestStart(nowS = 1.0, delayS = 3.0)
        executor.tick(nowS = 4.01, trackingNormal = true, linkAvailable = true)
        assertFalse(executor.active)
        assertNull(executor.pending)
        assertTrue(executor.status.contains("跟随未启动"))
        assertTrue(link.drives.isEmpty())
    }

    @Test
    fun lostTargetStopsAndResumesWhenVisibleAgain() {
        val link = FakeLink()
        val executor = executor(link)
        executor.observe(listOf(centred), 1.0)
        executor.requestStart(1.0, delayS = 3.0)
        executor.observe(listOf(centred), 3.95)
        executor.tick(4.01, trackingNormal = true, linkAvailable = true)
        assertTrue(executor.active)
        assertTrue(link.drives.isNotEmpty())

        // More than the 0.60 s observation TTL later, with no new detection.
        executor.tick(4.70, trackingNormal = true, linkAvailable = true)
        assertTrue(executor.active)
        assertTrue(executor.status.contains("无有效目标"))
        val drivesBefore = link.drives.size

        executor.observe(listOf(centred), 4.80)
        executor.tick(4.85, trackingNormal = true, linkAvailable = true)
        assertEquals(drivesBefore + 1, link.drives.size)
    }

    @Test
    fun linkLossAndCameraLossStopImmediately() {
        val link = FakeLink()
        val executor = executor(link)
        executor.observe(listOf(centred), 1.0)
        executor.requestStart(1.0, delayS = 3.0)
        executor.observe(listOf(centred), 3.95)
        executor.tick(4.01, trackingNormal = true, linkAvailable = true)
        executor.tick(4.06, trackingNormal = true, linkAvailable = false)
        assertFalse(executor.active)

        val stoppedDrives = link.drives.size
        executor.tick(4.11, trackingNormal = true, linkAvailable = true)
        assertEquals(stoppedDrives, link.drives.size)
    }

    @Test
    fun manualStopClearsPendingAndDrivesZero() {
        val link = FakeLink()
        val executor = executor(link)
        executor.observe(listOf(centred), 1.0)
        executor.requestStart(1.0, delayS = 3.0)
        executor.stop("已停车。")
        assertFalse(executor.active)
        assertNull(executor.pending)
        assertNull(executor.deadlineS)
        assertEquals("已停车。", executor.status)
        assertTrue(link.stops >= 1)
    }

    @Test
    fun nearHoldingOnlyEngagesWhenDepthStoppingIsEnabled() {
        val link = FakeLink()
        val executor = FollowExecutor(link, pwm)
        executor.applyOptions(FollowTestOptions().apply { stopWhenNear = true; stopDistanceM = 1.0 })
        executor.observe(listOf(centred), 1.0)
        executor.observe(listOf(centred), 1.1)
        executor.observe(listOf(centred), 1.2)
        executor.requestStart(1.2, delayS = 1.0)
        executor.observe(listOf(centred), 2.15)
        executor.tick(2.25, trackingNormal = true, linkAvailable = true)
        // No depth reading on Android: the executor refuses to drive forward.
        assertTrue(link.drives.all { it.first == 0.0 && it.second == 0.0 })
        assertTrue(executor.gateReason.contains("距离未知"))
    }
}
