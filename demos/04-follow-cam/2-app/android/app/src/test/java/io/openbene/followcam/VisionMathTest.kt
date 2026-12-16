package io.openbene.followcam

import io.openbene.followcam.vision.BoxF
import io.openbene.followcam.vision.VisionMath
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class VisionMathTest {
    @Test
    fun landscapeFrameIsLetterboxedIntoSquareModelInput() {
        val lb = VisionMath.letterbox(rawWidth = 640, rawHeight = 480, rotation = 0)
        assertEquals(640, lb.uprightWidth)
        assertEquals(480, lb.uprightHeight)
        assertEquals(300f, lb.scaledWidth, 1e-4f)
        assertEquals(225f, lb.scaledHeight, 1e-4f)
        assertEquals(0f, lb.padX, 1e-4f)
        assertEquals(37.5f, lb.padY, 1e-4f)
        assertEquals(0.46875f, lb.scale, 1e-5f)
    }

    @Test
    fun modelCoordinatesAreMappedBackOutOfTheLetterbox() {
        val lb = VisionMath.letterbox(640, 480, 0)
        val box = VisionMath.modelBoxToFrame(BoxF(0.1f, 0.125f, 0.9f, 0.875f), lb)
        assertNotNull(box)
        assertEquals(0.1f, box!!.x1, 1e-4f)
        assertEquals(0.9f, box.x2, 1e-4f)
        assertEquals(0f, box.y1, 1e-4f)
        assertEquals(1f, box.y2, 1e-4f)
    }

    @Test
    fun boxOnlyInPaddingIsRejected() {
        val lb = VisionMath.letterbox(640, 480, 0)
        assertNull(VisionMath.modelBoxToFrame(BoxF(0.1f, 0.0f, 0.9f, 0.1f), lb))
    }

    @Test
    fun wideViewCentreCropsTheFrame() {
        val visible = VisionMath.visibleBox(
            BoxF(0.3f, 0.4f, 0.5f, 0.6f),
            frameAspect = 4f / 3f,
            viewAspect = 2f,
        )
        assertNotNull(visible)
        // Visible width is 2/3 of the frame, centred at 0.5 -> starts at 1/6.
        assertEquals((0.3f - 1f / 6f) / (2f / 3f), visible!!.x1, 1e-4f)
        assertEquals((0.5f - 1f / 6f) / (2f / 3f), visible.x2, 1e-4f)
        assertEquals(0.4f, visible.y1, 1e-4f)
    }

    @Test
    fun boxOutsideTheVisibleCropIsDropped() {
        assertNull(VisionMath.visibleBox(BoxF(0.0f, 0.4f, 0.1f, 0.6f), 4f / 3f, 2f))
    }

    @Test
    fun rotationMatchesTheCamera2Formula() {
        assertEquals(0, VisionMath.rotationDegrees(90, 90))
        assertEquals(180, VisionMath.rotationDegrees(90, 270))
        assertEquals(90, VisionMath.rotationDegrees(90, 0))
    }

    @Test
    fun previewLayoutPreservesTheCameraAspect() {
        val layout = VisionMath.previewLayout(
            parentWidth = 2800,
            parentHeight = 1280,
            previewWidth = 1280,
            previewHeight = 720,
            rotation = 0,
        )
        assertEquals(2800, layout.width)
        assertEquals(1575, layout.height)
        assertEquals(
            1280f / 720f,
            layout.width.toFloat() / layout.height,
            1e-3f,
        )
    }
}
