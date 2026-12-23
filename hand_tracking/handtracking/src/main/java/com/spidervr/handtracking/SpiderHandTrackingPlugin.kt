package com.spidervr.handtracking

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.os.SystemClock
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject
import java.nio.ByteBuffer
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class SpiderHandTrackingPlugin(godot: Godot) : GodotPlugin(godot) {
    companion object {
        private val HANDS_FRAME = SignalInfo("hands_frame", String::class.java)
        private val TRACKING_ERROR = SignalInfo("tracking_error", String::class.java)
    }

    private var provider: ProcessCameraProvider? = null
    private var analyzer: ImageAnalysis? = null
    private var landmarker: HandLandmarker? = null
    private var cameraExecutor: ExecutorService? = null
    private val running = AtomicBoolean(false)
    @Volatile private var lastTimestamp = 0L

    override fun getPluginName() = "SpiderHandTracking"
    override fun getPluginSignals() = setOf(HANDS_FRAME, TRACKING_ERROR)

    @UsedByGodot
    fun isAvailable(): Boolean = true

    @UsedByGodot
    fun startTracking(): Boolean {
        val activity = getActivity() ?: return false
        if (activity.checkSelfPermission(android.Manifest.permission.CAMERA) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            return false
        }
        if (running.get()) return true

        try {
            val base = BaseOptions.builder()
                .setModelAssetPath("hand_landmarker.task")
                .build()
            val options = HandLandmarker.HandLandmarkerOptions.builder()
                .setBaseOptions(base)
                .setRunningMode(RunningMode.VIDEO)
                .setNumHands(2)
                .setMinHandDetectionConfidence(0.55f)
                .setMinHandPresenceConfidence(0.55f)
                .setMinTrackingConfidence(0.55f)
                .build()
            landmarker = HandLandmarker.createFromOptions(activity, options)
        } catch (error: Exception) {
            emitError("Не удалось загрузить модель распознавания: ${error.message}")
            return false
        }

        cameraExecutor = Executors.newSingleThreadExecutor()
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            try {
                val cameraProvider = future.get()
                provider = cameraProvider
                val imageAnalysis = ImageAnalysis.Builder()
                    .setTargetResolution(android.util.Size(640, 480))
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .build()
                imageAnalysis.setAnalyzer(cameraExecutor!!) { image -> analyzeFrame(image) }
                cameraProvider.unbindAll()
                running.set(true)
                cameraProvider.bindToLifecycle(
                    activity as LifecycleOwner,
                    CameraSelector.DEFAULT_BACK_CAMERA,
                    imageAnalysis
                )
                analyzer = imageAnalysis
            } catch (error: Exception) {
                emitError("Не удалось запустить заднюю камеру: ${error.message}")
                stopTrackingInternal()
            }
        }, ContextCompat.getMainExecutor(activity))
        return true
    }

    private fun analyzeFrame(image: ImageProxy) {
        try {
            val plane = image.planes[0]
            val buffer = plane.buffer
            val bitmap = Bitmap.createBitmap(image.width, image.height, Bitmap.Config.ARGB_8888)
            val pixels = IntArray(image.width * image.height)
            for (y in 0 until image.height) {
                for (x in 0 until image.width) {
                    val offset = y * plane.rowStride + x * plane.pixelStride
                    val red = buffer.get(offset).toInt() and 0xff
                    val green = buffer.get(offset + 1).toInt() and 0xff
                    val blue = buffer.get(offset + 2).toInt() and 0xff
                    val alpha = buffer.get(offset + 3).toInt() and 0xff
                    pixels[y * image.width + x] = Color.argb(alpha, red, green, blue)
                }
            }
            bitmap.setPixels(pixels, 0, image.width, 0, 0, image.width, image.height)
            val rotation = Matrix().apply {
                postRotate(image.imageInfo.rotationDegrees.toFloat())
            }
            val uprightBitmap = Bitmap.createBitmap(
                bitmap, 0, 0, bitmap.width, bitmap.height, rotation, true
            )
            val mpImage = BitmapImageBuilder(uprightBitmap).build()
            val timestamp = maxOf(SystemClock.uptimeMillis(), lastTimestamp + 1L)
            lastTimestamp = timestamp
            val result = landmarker?.detectForVideo(mpImage, timestamp)
            if (result != null) {
                val payload = serializeResult(result)
                if (running.get()) emitSignal(HANDS_FRAME.name, payload)
            }
            if (uprightBitmap !== bitmap) uprightBitmap.recycle()
            bitmap.recycle()
        } catch (error: Exception) {
            emitError("Ошибка обработки кадра камеры: ${error.message}")
        } finally {
            image.close()
        }
    }

    private fun serializeResult(result: HandLandmarkerResult): String {
        val hands = JSONArray()
        val landmarks = result.landmarks()
        val handedness = result.handedness()
        for (index in landmarks.indices) {
            val hand = JSONObject()
            val categories = handedness.getOrNull(index)
            hand.put("side", categories?.firstOrNull()?.categoryName() ?: "Unknown")
            val points = JSONArray()
            for (point in landmarks[index]) {
                val item = JSONObject()
                item.put("x", point.x())
                item.put("y", point.y())
                item.put("z", point.z())
                points.put(item)
            }
            hand.put("landmarks", points)
            hands.put(hand)
        }
        return hands.toString()
    }

    private fun emitError(message: String) {
        emitSignal(TRACKING_ERROR.name, message)
    }

    @UsedByGodot
    fun stopTracking() {
        val activity = getActivity()
        if (activity == null) {
            stopTrackingInternal()
        } else {
            activity.runOnUiThread { stopTrackingInternal() }
        }
    }

    private fun stopTrackingInternal() {
        running.set(false)
        try { analyzer?.clearAnalyzer() } catch (_: Exception) {}
        try { provider?.unbindAll() } catch (_: Exception) {}
        analyzer = null
        provider = null
        try { landmarker?.close() } catch (_: Exception) {}
        landmarker = null
        cameraExecutor?.shutdownNow()
        cameraExecutor = null
    }

    override fun onMainDestroy() {
        stopTrackingInternal()
    }
}
