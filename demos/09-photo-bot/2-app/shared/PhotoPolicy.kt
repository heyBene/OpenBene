package io.openbene.followcam

import io.openbene.followcam.vision.Detection

object PhotoPolicy {
    fun groupReady(detections: List<Detection>, people: Int): Boolean {
        val persons = detections.filter { it.classId == 0 && it.score.isFinite() && it.score >= .5f }
        return persons.size >= people && persons.all {
            it.box.x1 >= .06f && it.box.x2 <= .94f && it.box.y1 >= .08f && it.box.y2 <= .92f
        }
    }

    /** Laplacian variance, penalised by clipped shadows and highlights. */
    fun sharpness(gray: IntArray, width: Int, height: Int): Double {
        require(width >= 3 && height >= 3 && gray.size == width * height)
        var sum = 0.0
        var squares = 0.0
        var clipped = 0
        var count = 0
        for (y in 1 until height - 1) for (x in 1 until width - 1) {
            val i = y * width + x
            val v = gray[i - 1] + gray[i + 1] + gray[i - width] + gray[i + width] - 4 * gray[i]
            sum += v
            squares += v.toDouble() * v
            if (gray[i] <= 8 || gray[i] >= 247) clipped++
            count++
        }
        val variance = (squares / count - (sum / count) * (sum / count)).coerceAtLeast(0.0)
        return variance * (1.0 - clipped.toDouble() / count)
    }
}
