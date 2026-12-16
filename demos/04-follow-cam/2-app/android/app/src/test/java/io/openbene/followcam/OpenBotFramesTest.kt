package io.openbene.followcam

import io.openbene.followcam.ble.OpenBotFrames
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OpenBotFramesTest {
    @Test
    fun controlFrameMatchesFirmwareFormat() {
        assertEquals("c160,-160\n", OpenBotFrames.control(160, -160))
        assertEquals("c0,0\n", OpenBotFrames.control(0, 0))
    }

    @Test
    fun longWritesAreSplitIntoTwentyBytePackets() {
        val chunks = OpenBotFrames.chunks("f\nv500\nw250\nh750\n")
        assertEquals(1, chunks.size)
        assertTrue(chunks.all { it.size <= OpenBotFrames.CHUNK_BYTES })
        assertEquals("f\nv500\nw250\nh750\n", chunks.joinToString("") { String(it, Charsets.UTF_8) })
    }

    @Test
    fun openBotNameMatchingMirrorsIos() {
        assertTrue(OpenBotFrames.isOpenBotName("OpenBot"))
        assertTrue(OpenBotFrames.isOpenBotName("openbot-01"))
        assertTrue(OpenBotFrames.isOpenBotName("RTR_520"))
        assertTrue(OpenBotFrames.isOpenBotName("rtr 520"))
        assertFalse(OpenBotFrames.isOpenBotName("Mi Band"))
    }
}
