package se.movera.driver

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import android.view.Surface
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Job 33 (lib/core/identity/device_face_camera.dart): finds the face in one camera picture, on the phone (ML Kit,
 * bundled), and makes the JPEG of a picture. Pictures stay in memory: nothing here writes a file or a log line.
 * The detector is made on the first picture, so an app that never opens the scan never starts it.
 */
object FaceLook {
    private val work = Executors.newSingleThreadExecutor()

    private val detector: FaceDetector by lazy {
        FaceDetection.getClient(
            // The fast mode alone gives no head angles.
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_ACCURATE)
                .setMinFaceSize(0.2f)
                .build(),
        )
    }

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "se.movera.driver/face")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "look" -> look(call, turn(call, activity), result)
                        "jpeg" -> jpeg(call, turn(call, activity), activity, result)
                        else -> result.notImplemented()
                    }
                } catch (_: Throwable) {
                    result.error("face", null, null)
                }
            }
    }

    private fun look(call: MethodCall, turn: Int, result: MethodChannel.Result) {
        val image = InputImage.fromByteArray(
            call.argument<ByteArray>("bytes")!!,
            call.argument<Int>("width")!!,
            call.argument<Int>("height")!!,
            turn,
            InputImage.IMAGE_FORMAT_NV21,
        )
        detector.process(image)
            .addOnSuccessListener { faces ->
                val face = faces.firstOrNull()
                // ML Kit: Y positive = towards the right side of the picture. The picture is not mirrored, so that
                // is the driver's left. X positive = up.
                result.success(
                    listOf(
                        faces.size.toDouble(),
                        -(face?.headEulerAngleY ?: 0f).toDouble(),
                        (face?.headEulerAngleX ?: 0f).toDouble(),
                    ),
                )
            }
            .addOnFailureListener { result.error("face", null, null) }
            .addOnCanceledListener { result.error("face", null, null) }
    }

    private fun jpeg(call: MethodCall, turn: Int, activity: Activity, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")!!
        val width = call.argument<Int>("width")!!
        val height = call.argument<Int>("height")!!
        val maxBytes = call.argument<Int>("maxBytes")!!
        work.execute {
            val photo = try {
                upright(bytes, width, height, turn, maxBytes)
            } catch (_: Throwable) {
                null
            }
            activity.runOnUiThread {
                if (photo == null) result.error("face", null, null) else result.success(photo)
            }
        }
    }

    private fun upright(bytes: ByteArray, width: Int, height: Int, turn: Int, maxBytes: Int): ByteArray? {
        val raw = ByteArrayOutputStream()
        YuvImage(bytes, ImageFormat.NV21, width, height, null).compressToJpeg(Rect(0, 0, width, height), 95, raw)
        val sideways = BitmapFactory.decodeByteArray(raw.toByteArray(), 0, raw.size()) ?: return null
        val matrix = Matrix().apply { postRotate(turn.toFloat()) }
        val picture = Bitmap.createBitmap(sideways, 0, 0, sideways.width, sideways.height, matrix, true)
        try {
            for (quality in intArrayOf(88, 78, 68, 55, 40)) {
                val out = ByteArrayOutputStream()
                picture.compress(Bitmap.CompressFormat.JPEG, quality, out)
                if (out.size() <= maxBytes) return out.toByteArray()
            }
            return null
        } finally {
            if (picture !== sideways) picture.recycle()
            sideways.recycle()
        }
    }

    /** How far the front camera's picture must turn to stand upright. */
    private fun turn(call: MethodCall, activity: Activity): Int {
        @Suppress("DEPRECATION")
        val screen = when (activity.windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
        return frontCameraTurn(call.argument<Int>("sensor")!!, screen)
    }

    internal fun frontCameraTurn(sensor: Int, screen: Int): Int = (sensor + screen) % 360
}
