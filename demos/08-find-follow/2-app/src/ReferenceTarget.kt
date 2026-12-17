package io.openbene.followcam

import io.openbene.followcam.vision.Detection

object ReferenceTarget {
    fun select(detections: List<Detection>): TargetClass? {
        val best = detections.filter { detection ->
            detection.score.isFinite() && detection.score >= 0.5f &&
                TargetClass.entries.any { it.cocoId == detection.classId }
        }.maxByOrNull { it.score } ?: return null
        return TargetClass.entries.first { it.cocoId == best.classId }
    }
}
