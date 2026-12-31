package se.movera.driver

import android.Manifest
import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import org.json.JSONObject

// Stripe PaymentSheet (Pay Movera, DRAFT) needs a FragmentActivity and an AppCompat theme.
class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // v0.18.157 (owner 2026-11-24 "Add to admin all kind of crash"): before the Flutter engine starts.
        MoveraCrashCatcher.install(applicationContext)
        super.onCreate(savedInstanceState)
        // TestFlight 124 (owner: "Start With the color of the mode in that moment"): the
        // window behind Flutter's first frame in the look the app showed last, dark or light,
        // whatever the phone's setting (MoveraBootLook). Nothing saved: the phone's, as before.
        MoveraBootLook.windowGround(
            bootLookNow(),
            R.color.movera_launch_dark,
            R.color.movera_launch_light,
        )?.let { window.setBackgroundDrawableResource(it) }
        createOfferChannels()
    }

    // TestFlight 124: Android 13+ shows the NEXT launch's splash in the look the app
    // showed last (fixed in advance, so not the look of the next start's moment), dark or light (the system remembers it; 0 = nothing saved: the default,
    // the phone's setting).
    // Set when the app goes to the background, after Flutter saved the look.
    override fun onStop() {
        super.onStop()
        if (Build.VERSION.SDK_INT >= 33) {
            splashScreen.setSplashScreenTheme(
                MoveraBootLook.splashTheme(
                    savedBootLook(),
                    R.style.LaunchThemeDark,
                    R.style.LaunchThemeLight,
                ),
            )
        }
    }

    private fun savedBootLook(): String? =
        getSharedPreferences(MoveraBootLook.FILE, Context.MODE_PRIVATE)
            .getString(MoveraBootLook.KEY, null)

    // The look of this moment by the phone's clock (Auto: the saved next sunset / sunrise).
    private fun bootLookNow(): String? {
        val prefs = getSharedPreferences(MoveraBootLook.FILE, Context.MODE_PRIVATE)
        return MoveraBootLook.lookAt(
            prefs.getString(MoveraBootLook.KEY, null),
            prefs.getString(MoveraBootLook.SWITCH1, null),
            prefs.getString(MoveraBootLook.SWITCH2, null),
            System.currentTimeMillis(),
        )
    }

    // BQ-V43 (G4 decision 1 + E6, contract driverOffers.push.native): the
    // server sends Exclusive and hand-sent offers on "movera_offers" (Movera
    // offer sound, vibration, high importance) and Radar offers on
    // "movera_offers_quiet" (no sound, no vibration). Android keeps a
    // channel once made; making it again only renames it.
    // SOUND-VOICE offer sound picker (owner GO ~19:30 UTC 30 Dec): one loud
    // channel per sound the driver can pick, "movera_offers_<id>" with
    // res/raw/movera_offer_<id> (lib/core/sound/offer_sounds.dart); Movera
    // stays "movera_offers". A channel's sound cannot change once made, so
    // each sound has its own.
    private fun createOfferChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val audio = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        fun loud(id: String, name: String, raw: Int): NotificationChannel {
            val channel = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
            channel.setSound(Uri.parse("android.resource://" + packageName + "/" + raw), audio)
            channel.enableVibration(true)
            channel.vibrationPattern = longArrayOf(0, 300, 150, 300)
            return channel
        }
        val title = getString(R.string.offer_channel)
        val channels = mutableListOf(loud("movera_offers", title, R.raw.movera_offer))
        for ((id, raw) in OFFER_SOUNDS) {
            val name = id.replaceFirstChar { it.uppercase() }
            channels.add(loud("movera_offers_" + id, "$title · $name", raw))
        }
        val quiet = NotificationChannel(
            "movera_offers_quiet",
            getString(R.string.offer_quiet_channel),
            NotificationManager.IMPORTANCE_DEFAULT,
        )
        quiet.setSound(null, null)
        quiet.enableVibration(false)
        channels.add(quiet)
        manager.createNotificationChannels(channels)
    }

    // D14-7: Android 13+ needs POST_NOTIFICATIONS for the "Movera is online"
    // notice; Go online asks once (lib/core/push/notification_permission.dart).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Fable review 2026-12-02 (A1, A3): the Face ID token behind a per-use Keystore key.
        BiometricVault.register(flutterEngine, this)
        // Audit 2026-11-20 item 2: the screen stays on during an active trip
        // (lib/core/device/screen_awake.dart); a window flag, no permission.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "se.movera.driver/screen",
        ).setMethodCallHandler { call, result ->
            if (call.method != "keepOn") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (call.arguments == true) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
            result.success(null)
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "se.movera.driver/notifications",
        ).setMethodCallHandler { call, result ->
            // Stale standing fix (lib/core/live/fix_freshness.dart): "Your
            // position is old" while Movera is in the background.
            if (call.method == "staleFix") {
                showStaleFix(call.argument<String>("title"), call.argument<String>("body"))
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method == "staleFixClear") {
                getSystemService(NotificationManager::class.java)?.cancel(STALE_FIX_ID)
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method != "request") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (Build.VERSION.SDK_INT < 33 ||
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            ) {
                result.success(true)
                return@setMethodCallHandler
            }
            if (pending != null) {
                result.success(false)
                return@setMethodCallHandler
            }
            pending = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != ASK) return
        pending?.success(
            grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED,
        )
        pending = null
    }

    private fun showStaleFix(title: String?, body: String?) {
        try {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        STALE_FIX_CHANNEL,
                        getString(R.string.position_channel),
                        NotificationManager.IMPORTANCE_HIGH,
                    ),
                )
            }
            val open = PendingIntent.getActivity(
                this,
                STALE_FIX_ID,
                Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, STALE_FIX_CHANNEL)
            } else {
                Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
            }
            manager.notify(
                STALE_FIX_ID,
                builder
                    .setSmallIcon(R.drawable.ic_stat_online)
                    .setContentTitle(title ?: "")
                    .setContentText(body ?: "")
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .setCategory(Notification.CATEGORY_STATUS)
                    .build(),
            )
        } catch (_: Throwable) {
            // A notice must never crash the app; the banner shows on return.
        }
    }

    private companion object {
        const val ASK = 7914
        const val STALE_FIX_ID = 7915
        const val STALE_FIX_CHANNEL = "movera_position"

        // The 10 picked-sound channels (Movera is "movera_offers"), in the
        // order of OfferSounds.ids.
        val OFFER_SOUNDS = listOf(
            "sonar" to R.raw.movera_offer_sonar,
            "echo" to R.raw.movera_offer_echo,
            "hop" to R.raw.movera_offer_hop,
            "twin" to R.raw.movera_offer_twin,
            "ladder" to R.raw.movera_offer_ladder,
            "blip" to R.raw.movera_offer_blip,
            "signal" to R.raw.movera_offer_signal,
            "glide" to R.raw.movera_offer_glide,
            "knock" to R.raw.movera_offer_knock,
            "wave" to R.raw.movera_offer_wave,
        )
    }
}

/**
 * v0.18.157 crash catcher (contract.json#crashCatcher.nativeReason), no third-party SDK: an uncaught Java/Kotlin
 * exception writes its class, message and stack to files/movera_native_crash.json (then the previous handler runs, so
 * Android closes the app as before); on Android 11+ the last ApplicationExitInfo names a native crash, an ANR or a
 * crash when no file was written (each exit once). movera_device.json carries the model and the Android version. The
 * Dart side reads and deletes the crash file at the next launch. Keep the names in step with crash_files.dart.
 */
object MoveraCrashCatcher {
    @Volatile private var installed = false

    fun install(context: Context) {
        if (installed) return
        installed = true
        try {
            val dir = context.filesDir
            val crashFile = File(dir, "movera_native_crash.json")
            File(dir, "movera_device.json").writeText(
                JSONObject()
                    .put("model", "${Build.MANUFACTURER} ${Build.MODEL}".take(80))
                    .put("os", "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})")
                    .toString(),
            )
            val previous = Thread.getDefaultUncaughtExceptionHandler()
            Thread.setDefaultUncaughtExceptionHandler { thread, error ->
                try {
                    if (!crashFile.exists()) {
                        crashFile.writeText(
                            JSONObject()
                                .put("name", error.javaClass.name)
                                .put("reason", (error.message ?: "").take(1000))
                                .put("stack", Log.getStackTraceString(error).take(12000))
                                .put("thread", thread.name)
                                .toString(),
                        )
                    }
                } catch (_: Throwable) {
                }
                previous?.uncaughtException(thread, error)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) lastExit(context, crashFile)
        } catch (_: Throwable) {
            // The catcher must never stop the app from starting.
        }
    }

    private fun lastExit(context: Context, crashFile: File) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        try {
            val manager = context.getSystemService(ActivityManager::class.java) ?: return
            val last = manager.getHistoricalProcessExitReasons(context.packageName, 0, 1).firstOrNull() ?: return
            val prefs = context.getSharedPreferences("movera_crash_catcher", Context.MODE_PRIVATE)
            if (prefs.getLong("lastExitAt", 0L) == last.timestamp) return
            prefs.edit().putLong("lastExitAt", last.timestamp).apply()
            val name = when (last.reason) {
                ApplicationExitInfo.REASON_CRASH_NATIVE -> "REASON_CRASH_NATIVE"
                ApplicationExitInfo.REASON_ANR -> "REASON_ANR"
                ApplicationExitInfo.REASON_CRASH -> "REASON_CRASH"
                else -> return
            }
            if (crashFile.exists()) return
            crashFile.writeText(
                JSONObject()
                    .put("name", name)
                    .put("reason", (last.description ?: "").take(1000))
                    .put("stack", "")
                    .toString(),
            )
        } catch (_: Throwable) {
        }
    }
}
