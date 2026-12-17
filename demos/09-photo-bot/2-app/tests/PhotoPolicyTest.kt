package io.openbene.followcam

import io.openbene.followcam.vision.*
import org.junit.Assert.*
import org.junit.Test

class PhotoPolicyTest {
    private val person = Detection(BoxF(.2f, .2f, .6f, .8f), .8f, 0)
    @Test fun requiresExpectedCountAndMargins() {
        assertTrue(PhotoPolicy.groupReady(listOf(person), 1))
        assertFalse(PhotoPolicy.groupReady(listOf(person), 2))
        assertFalse(PhotoPolicy.groupReady(listOf(person.copy(box = BoxF(0f, .2f, .6f, .8f))), 1))
        assertFalse(PhotoPolicy.groupReady(listOf(person.copy(classId = 16)), 1))
        assertFalse(PhotoPolicy.groupReady(listOf(person.copy(score = Float.NaN)), 1))
    }
    @Test fun sharperEdgesOutrankFlatAndClippedImages() {
        val flat = IntArray(100) { 128 }
        val edges = IntArray(100) { if (it % 10 < 5) 60 else 190 }
        assertTrue(PhotoPolicy.sharpness(edges, 10, 10) > PhotoPolicy.sharpness(flat, 10, 10))
        assertEquals(0.0, PhotoPolicy.sharpness(IntArray(100) { 255 }, 10, 10), 0.001)
    }
}
