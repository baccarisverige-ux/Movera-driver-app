package se.movera.driver

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** TestFlight 124: the saved look turns the native start dark only for the word `dark`. */
class MoveraBootLookTest {
    @Test
    fun onlyTheWordDarkTurnsTheStartDark() {
        assertTrue(MoveraBootLook.isDark("dark"))
        assertFalse(MoveraBootLook.isDark("light"))
        assertFalse(MoveraBootLook.isDark(null))
        assertFalse(MoveraBootLook.isDark(""))
        assertFalse(MoveraBootLook.isDark("system"))
        assertFalse(MoveraBootLook.isDark("Dark"))
    }

    @Test
    fun onlyTheWordLightTurnsTheStartLight() {
        assertTrue(MoveraBootLook.isLight("light"))
        assertFalse(MoveraBootLook.isLight("dark"))
        assertFalse(MoveraBootLook.isLight(null))
        assertFalse(MoveraBootLook.isLight(""))
        assertFalse(MoveraBootLook.isLight("Light"))
    }

    @Test
    fun theNextSplashFollowsTheSavedLookBothWays() {
        // Owner (TestFlight 124): "Start With the color of the mode in that moment".
        assertEquals(42, MoveraBootLook.splashTheme("dark", 42, 7))
        assertEquals(7, MoveraBootLook.splashTheme("light", 42, 7))
        // Nothing saved (flag off, fresh install): 0, the phone's setting.
        assertEquals(0, MoveraBootLook.splashTheme(null, 42, 7))
        assertEquals(0, MoveraBootLook.splashTheme("system", 42, 7))
    }

    @Test
    fun theWindowGroundFollowsTheSavedLookBothWays() {
        assertEquals(42, MoveraBootLook.windowGround("dark", 42, 7))
        assertEquals(7, MoveraBootLook.windowGround("light", 42, 7))
        assertNull(MoveraBootLook.windowGround(null, 42, 7))
    }

    @Test
    fun theKeyIsTheOneFlutterWrites() {
        assertEquals("FlutterSharedPreferences", MoveraBootLook.FILE)
        assertEquals("flutter.movera.bootLook", MoveraBootLook.KEY)
    }
}
