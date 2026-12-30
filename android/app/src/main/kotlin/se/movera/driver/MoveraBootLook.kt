package se.movera.driver

/**
 * TestFlight 124 (owner: "when close and reopen its black but for less than second its
 * white"): the look the app showed last, saved by Flutter (lib/core/appearance/
 * boot_ground_stub.dart, shared_preferences key `movera.bootLook`, `dark` or `light`).
 * MainActivity reads it so the window behind Flutter's first frame, and on Android 13+
 * the next launch's splash, are dark when the app was dark. Nothing saved (the
 * dark-mode flag off, or a fresh install): the phone's own setting, as before.
 */
object MoveraBootLook {
    /** shared_preferences' file and key on Android (its legacy API, the one the app uses). */
    const val FILE = "FlutterSharedPreferences"
    const val KEY = "flutter.movera.bootLook"

    /** Only the word `dark` turns the start dark. */
    fun isDark(saved: String?): Boolean = saved == "dark"

    /** Only the word `light` turns the start light (red: not yet). */
    fun isLight(saved: String?): Boolean = false

    /** The splash theme for the next launch: [dark], or 0 (the default, Resources.ID_NULL). */
    fun splashTheme(saved: String?, dark: Int, light: Int): Int = if (isDark(saved)) dark else 0

    /** The window ground behind the first frame: [dark], or null (the theme's, the phone's). */
    fun windowGround(saved: String?, dark: Int, light: Int): Int? = if (isDark(saved)) dark else null
}
