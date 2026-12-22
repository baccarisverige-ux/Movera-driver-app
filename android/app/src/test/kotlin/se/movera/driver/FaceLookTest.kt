package se.movera.driver

import org.junit.Assert.assertEquals
import org.junit.Test

/** Job 33: the front camera's picture stands upright in every hold of the phone. */
class FaceLookTest {
    @Test
    fun turnsTheFrontPictureUpright() {
        assertEquals(270, FaceLook.frontCameraTurn(270, 0))
        assertEquals(0, FaceLook.frontCameraTurn(270, 90))
        assertEquals(180, FaceLook.frontCameraTurn(270, 270))
        assertEquals(90, FaceLook.frontCameraTurn(90, 0))
    }
}
