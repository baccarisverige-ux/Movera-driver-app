package se.movera.driver

/**
 * TestFlight 124 (owner: "when close and reopen its black but for less than second its
 * white", then "Start With the color of the mode in that moment"): the look the app showed
 * last, saved by Flutter (lib/core/appearance/
 * boot_ground_stub.dart, shared_preferences key `movera.bootLook`, `dark` or `light`).
 * MainActivity reads it so the window behind Flutter's first frame, and on Android 13+
 * the next launch's splash, are in that look (dark or light), whatever the phone's setting. Nothing saved (the
 * dark-mode flag off, or a fresh install): the phone's own setting, as before.
 */
object MoveraBootLook {
    /** shared_preferences' file and key on Android (its legacy API, the one the app uses). */
    const val FILE = "FlutterSharedPreferences"
    const val KEY = "flutter.movera.bootLook"

    /** The next two moments Auto turns the look (epoch ms, as text; none for a pick). */
    const val SWITCH1 = "flutter.movera.bootLookSwitch1"
    const val SWITCH2 = "flutter.movera.bootLookSwitch2"

    /** The look at [nowMs] by the phone's clock (red: not yet, the saved one). */
    fun lookAt(saved: String?, first: String?, second: String?, nowMs: Long): String? = saved

    /** Only the word `dark` turns the start dark. */
    fun isDark(saved: String?): Boolean = saved == "dark"

    /** Only the word `light` turns the start light. */
    fun isLight(saved: String?): Boolean = saved == "light"

    /**
     * The splash theme for the next launch (owner, TestFlight 124: "Start With the color of
     * the mode in that moment"): [dark] or [light] from the saved look, or 0 (the default,
     * Resources.ID_NULL: the phone's setting) when nothing is saved.
     */
    fun splashTheme(saved: String?, dark: Int, light: Int): Int = when {
        isDark(saved) -> dark
        isLight(saved) -> light
        else -> 0
    }

    /** The window ground behind the first frame: [dark] or [light], or null (the theme's). */
    fun windowGround(saved: String?, dark: Int, light: Int): Int? = when {
        isDark(saved) -> dark
        isLight(saved) -> light
        else -> null
    }
}
