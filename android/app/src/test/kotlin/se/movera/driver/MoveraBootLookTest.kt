package se.movera.driver

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
    fun theNextSplashIsDarkOnlyAfterADarkApp() {
        assertEquals(42, MoveraBootLook.splashTheme("dark", 42))
        assertEquals(0, MoveraBootLook.splashTheme("light", 42))
        assertEquals(0, MoveraBootLook.splashTheme(null, 42))
    }

    @Test
    fun theKeyIsTheOneFlutterWrites() {
        assertEquals("FlutterSharedPreferences", MoveraBootLook.FILE)
        assertEquals("flutter.movera.bootLook", MoveraBootLook.KEY)
    }
}
