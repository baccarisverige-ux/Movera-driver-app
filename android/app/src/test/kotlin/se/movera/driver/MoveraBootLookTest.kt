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
    fun theLookInThatMomentByThePhonesClock() {
        // Owner (TestFlight 124): "Start With the color of the mode in that moment".
        val h = 3_600_000L
        val first = 100 * h
        val second = 116 * h
        val f = first.toString()
        val s = second.toString()
        // (saved, first, second, now) -> the look to start in.
        val table = listOf(
            listOf("light", f, s, first - 1) to "light",
            listOf("light", f, s, first) to "dark",
            listOf("light", f, s, second - 1) to "dark",
            listOf("light", f, s, second) to "light",
            listOf("dark", f, s, first - 1) to "dark",
            listOf("dark", f, s, first + h) to "light",
            listOf("dark", f, s, second + h) to "dark",
            // Missing, not numbers, not increasing: the saved look.
            listOf("light", null, s, first + h) to "light",
            listOf("light", f, null, first + h) to "light",
            listOf("light", "x", s, first + h) to "light",
            listOf("light", s, f, first + h) to "light",
            listOf("light", f, f, first) to "light",
            // The first moment more than 36 h ago: the saved look.
            listOf("light", f, (first + 48 * h).toString(), first + 37 * h) to "light",
            listOf("light", f, (first + 48 * h).toString(), first + 35 * h) to "dark",
            // Nothing saved: nothing (the phone's setting), whatever the moments.
            listOf(null, f, s, first + h) to null,
        )
        for ((case, want) in table) {
            val got = MoveraBootLook.lookAt(
                case[0] as String?,
                case[1] as String?,
                case[2] as String?,
                case[3] as Long,
            )
            assertEquals("case $case", want, got)
        }
    }

    @Test
    fun theKeyIsTheOneFlutterWrites() {
        assertEquals("FlutterSharedPreferences", MoveraBootLook.FILE)
        assertEquals("flutter.movera.bootLook", MoveraBootLook.KEY)
    }
}
