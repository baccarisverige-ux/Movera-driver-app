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

    private const val HOUR = 3_600_000L

    /**
     * The look at [nowMs] by the phone's clock (owner: "the color of the mode in that
     * moment"): before [first] the saved look, from [first] until [second] the other one,
     * from [second] on the saved look again. Missing or unreadable moments, moments not in
     * order, or [first] more than 36 h ago: the saved look (an honest fallback). Nothing
     * saved: null (the phone's setting). The same rule as AppDelegate.swift.
     */
    fun lookAt(saved: String?, first: String?, second: String?, nowMs: Long): String? {
        if (!isDark(saved) && !isLight(saved)) return null
        val from = first?.toLongOrNull() ?: return saved
        val until = second?.toLongOrNull() ?: return saved
        if (until <= from || nowMs - from > 36 * HOUR || nowMs < from || nowMs >= until) {
            return saved
        }
        return if (isDark(saved)) "light" else "dark"
    }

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
