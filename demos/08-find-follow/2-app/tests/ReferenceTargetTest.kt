package io.openbene.followcam

import io.openbene.followcam.vision.BoxF
import io.openbene.followcam.vision.Detection
import org.junit.Assert.*
import org.junit.Test

class ReferenceTargetTest {
    private fun detection(id: Int, score: Float) = Detection(BoxF(.1f, .1f, .8f, .8f), score, id)

    @Test fun rejectsEmptyAndUnsupportedReferences() {
        assertNull(ReferenceTarget.select(emptyList()))
        assertNull(ReferenceTarget.select(listOf(detection(2, .99f))))
    }

    @Test fun rejectsWeakAndInvalidScores() {
        assertNull(ReferenceTarget.select(listOf(detection(0, .49f), detection(16, Float.NaN))))
    }

    @Test fun choosesHighestSupportedSubject() {
        assertEquals(TargetClass.DOG, ReferenceTarget.select(listOf(
            detection(2, .99f), detection(0, .7f), detection(16, .6f), detection(17, .9f))))
    }

    @Test fun acceptsAllThreeCategoriesAtThreshold() {
        TargetClass.entries.forEach { target ->
            assertEquals(target, ReferenceTarget.select(listOf(detection(target.cocoId, .5f))))
        }
    }
}
