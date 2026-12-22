package se.movera.driver

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityServiceException
import com.google.android.play.core.integrity.IntegrityTokenRequest
import com.google.android.play.core.integrity.model.IntegrityErrorCode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Job 33 (lib/core/identity/app_proof.dart): Google Play Integrity says that the identity scan comes from the real
 * app. Only the hash goes to Google. Nothing here writes a log line. Google is asked only when a scan is made.
 */
object AppProof {
    fun register(engine: FlutterEngine, context: Context) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "se.movera.driver/proof")
            .setMethodCallHandler { call, result ->
                if (call.method != "token") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val request = IntegrityTokenRequest.builder().setNonce(call.argument<String>("nonce")!!).build()
                    IntegrityManagerFactory.create(context).requestIntegrityToken(request)
                        .addOnSuccessListener { result.success(it.token()) }
                        .addOnFailureListener {
                            result.error(word((it as? IntegrityServiceException)?.errorCode), null, null)
                        }
                        .addOnCanceledListener { result.error("again", null, null) }
                } catch (_: Throwable) {
                    result.error("no", null, null)
                }
            }
    }

    /** `again`: Google's page says a later try can work. Everything else: not on this phone. */
    internal fun word(code: Int?): String = when (code) {
        IntegrityErrorCode.NETWORK_ERROR,
        IntegrityErrorCode.TOO_MANY_REQUESTS,
        IntegrityErrorCode.GOOGLE_SERVER_UNAVAILABLE,
        IntegrityErrorCode.CLIENT_TRANSIENT_ERROR,
        IntegrityErrorCode.INTERNAL_ERROR,
        -> "again"
        else -> "no"
    }
}
