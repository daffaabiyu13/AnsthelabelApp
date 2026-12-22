package id.my.ansthelabel.ansthelabel

import ai.deepar.ar.ARErrorType
import ai.deepar.ar.AREventListener
import ai.deepar.ar.DeepAR
import ai.deepar.ar.DeepARImageFormat
import android.app.Activity
import android.graphics.Bitmap
import android.media.Image
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.view.TextureRegistry
import java.nio.ByteBuffer

/**
 * One visit to the try-on screen: front camera frames go into DeepAR, which draws them with the
 * hijab on top into a Flutter texture.
 *
 * Everything runs on the main thread, the only one DeepAR takes calls from. [send] passes
 * `ready`, `face` (true or false) and `error` (`camera` or `engine`) on to Dart.
 */
class TryOnSession(
    private val activity: Activity,
    private val texture: TextureRegistry.SurfaceProducer,
    private val effect: String,
    private val node: String,
    private var color: List<Double>,
    private val send: (event: String, argument: Any?) -> Unit,
) : AREventListener {

    private val main = Handler(Looper.getMainLooper())
    private var deepAr: DeepAR? = null
    private var stopCamera: (() -> Unit)? = null

    private var initializedAt = 0L
    private val initialized get() = initializedAt > 0
    private var effectLoaded = false
    private var ready = false
    private var paused = false
    private var closed = false

    private val buffers = arrayOfNulls<ByteBuffer>(3)
    private var bufferIndex = 0

    fun open() = EngineSlot.request(this)

    /** Called by [EngineSlot] once the engine of the previous session is gone. */
    fun startEngine() {
        if (closed) return EngineSlot.free(this)
        activity.window.addFlags(FLAG_KEEP_SCREEN_ON)
        try {
            // Not the application context: DeepAR shows licence problems in a dialog.
            deepAr = DeepAR(activity).apply {
                setLicenseKey(BuildConfig.DEEPAR_LICENSE_KEY)
                initialize(activity, this@TryOnSession)
            }
            render()
            openCamera()
        } catch (e: Throwable) { // also a missing native library or WebView
            if (deepAr == null) EngineSlot.free(this)
            fail("engine", e)
        }
    }

    fun pause() {
        paused = true
        // Without a surface DeepAR would never finish starting up.
        if (initialized) deepAr?.setRenderSurface(null, 0, 0)
    }

    fun resume() {
        paused = false
        render()
    }

    fun resize(width: Int, height: Int) {
        texture.setSize(width, height)
        if (!paused) render()
    }

    private fun render() {
        deepAr?.setRenderSurface(texture.surface, texture.width, texture.height)
    }

    fun setColor(value: List<Double>) {
        color = value
        applyColor()
    }

    fun close() {
        if (closed) return
        closed = true
        activity.window.clearFlags(FLAG_KEEP_SCREEN_ON)
        stopCamera?.invoke()
        if (deepAr == null || initialized) {
            releaseSoon()
        } else {
            // DeepAR can't be stopped halfway through starting up: initialized() goes on from here.
            main.postDelayed(giveUp, STARTUP_TIMEOUT_MS)
        }
    }

    /**
     * DeepAR stops by itself soon after starting up when it refuses the licence key, and releasing
     * it at that very moment would crash the app. So a new engine first gets some time for that,
     * and the release is always posted: [shutdownFinished] may already be waiting for its turn.
     */
    private fun releaseSoon() {
        deepAr?.setRenderSurface(null, 0, 0)
        val age = SystemClock.uptimeMillis() - initializedAt
        main.postDelayed(release, maxOf(0L, LICENCE_CHECK_MS - age))
    }

    private val release = Runnable {
        val engine = deepAr
        deepAr = null
        if (engine != null) {
            engine.release()
            // Usually freed by shutdownFinished() right away, but DeepAR doesn't always call it.
            main.postDelayed(freeEngine, SHUTDOWN_TIMEOUT_MS)
        }
        // Throws when the Flutter engine is already gone, and the texture with it.
        runCatching { texture.release() }
    }

    private val freeEngine = Runnable { EngineSlot.free(this) }

    /** For an engine that never came up, so that the next session doesn't wait for it forever. */
    private val giveUp = Runnable {
        deepAr = null
        release.run()
        EngineSlot.free(this)
    }

    private fun openCamera() {
        val executor = ContextCompat.getMainExecutor(activity)
        val request = ProcessCameraProvider.getInstance(activity)
        request.addListener({
            if (closed) return@addListener
            try {
                val provider = request.get()
                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(CAMERA_SIZE)
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_NV21)
                    .build()
                analysis.setAnalyzer(executor) { image -> image.use { onFrame(analysis, it) } }
                provider.bindToLifecycle(
                    activity as LifecycleOwner,
                    CameraSelector.DEFAULT_FRONT_CAMERA,
                    analysis,
                )
                stopCamera = {
                    analysis.clearAnalyzer()
                    provider.unbind(analysis)
                }
            } catch (e: Exception) { // no front camera, or it can't be opened
                fail("camera", e)
            }
        }, executor)
    }

    private fun onFrame(analysis: ImageAnalysis, image: ImageProxy) {
        analysis.targetRotation = ContextCompat.getDisplayOrDefault(activity).rotation
        val engine = deepAr
        if (engine == null || !initialized || closed) return
        engine.receiveFrame(
            copyNv21(image),
            image.width,
            image.height,
            image.imageInfo.rotationDegrees,
            true,
            DeepARImageFormat.YUV_NV21,
            image.planes[2].pixelStride,
        )
        if (effectLoaded && !ready) {
            ready = true
            send("ready", null)
        }
    }

    /**
     * DeepAR wants the rows without padding, in a direct buffer that stays untouched while its own
     * thread reads it. In NV21 the V plane holds V and U in turn.
     */
    private fun copyNv21(image: ImageProxy): ByteBuffer {
        val size = image.width * image.height * 3 / 2
        bufferIndex = (bufferIndex + 1) % buffers.size
        val buffer = buffers[bufferIndex]?.takeIf { it.capacity() == size }
            ?: ByteBuffer.allocateDirect(size).also { buffers[bufferIndex] = it }
        copyRows(image.planes[0], image.width, image.height, buffer, 0)
        copyRows(image.planes[2], image.width, image.height / 2, buffer, image.width * image.height)
        buffer.rewind()
        return buffer
    }

    private fun copyRows(
        plane: ImageProxy.PlaneProxy,
        width: Int,
        rows: Int,
        target: ByteBuffer,
        offset: Int,
    ) {
        val source = plane.buffer.duplicate()
        val end = source.limit()
        for (row in 0 until rows) {
            val start = row * plane.rowStride
            // The very last row may stop one byte early.
            source.limit(minOf(start + width, end))
            source.position(start)
            target.position(offset + row * width)
            target.put(source)
        }
    }

    /** Works only once the effect is loaded, so [effectSwitched] calls it for the first colour. */
    private fun applyColor() {
        if (!effectLoaded) return
        val (r, g, b) = color.map { it.toFloat() }
        deepAr?.changeParameterVec4(node, "MeshRenderer", "u_color", r, g, b, 1f)
    }

    private fun fail(code: String, cause: Throwable?) {
        if (cause != null) Log.e(TAG, "Try-on failed: $code", cause)
        if (!closed) send("error", code)
    }

    override fun initialized() {
        initializedAt = SystemClock.uptimeMillis()
        main.removeCallbacks(giveUp)
        if (closed) return releaseSoon()
        try {
            activity.assets.open(effect).use { deepAr?.switchEffect("hijab", it) }
        } catch (e: Exception) {
            fail("engine", e)
        }
        if (paused) pause()
    }

    // Not called on the main thread, unlike the other events.
    override fun effectSwitched(slot: String?) {
        main.post {
            effectLoaded = true
            applyColor()
        }
    }

    override fun faceVisibilityChanged(faceVisible: Boolean) {
        if (!closed) send("face", faceVisible)
    }

    override fun error(errorType: ARErrorType?, error: String?) {
        Log.w(TAG, "DeepAR $errorType: $error")
        if (errorType == ARErrorType.ERROR && !ready) fail("engine", null)
    }

    override fun shutdownFinished() {
        if (deepAr != null) {
            // DeepAR has stopped by itself, see [releaseSoon].
            deepAr = null
            Log.e(TAG, "DeepAR stopped. Is the licence key valid for ${activity.packageName}?")
            fail("engine", null)
        }
        main.removeCallbacks(freeEngine)
        EngineSlot.free(this)
    }

    override fun screenshotTaken(screenshot: Bitmap?) = Unit
    override fun videoRecordingStarted() = Unit
    override fun videoRecordingFinished() = Unit
    override fun videoRecordingFailed() = Unit
    override fun videoRecordingPrepared() = Unit
    override fun imageVisibilityChanged(gameObjectName: String?, imageVisible: Boolean) = Unit
    override fun frameAvailable(frame: Image?) = Unit

    private companion object {
        const val TAG = "TryOn"
        const val STARTUP_TIMEOUT_MS = 8000L
        const val LICENCE_CHECK_MS = 3000L
        const val SHUTDOWN_TIMEOUT_MS = 2000L

        val CAMERA_SIZE: ResolutionSelector = ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_16_9_FALLBACK_AUTO_STRATEGY)
            .setResolutionStrategy(
                ResolutionStrategy(
                    Size(1280, 720),
                    ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                ),
            )
            .build()
    }
}

/**
 * DeepAR has a single engine per process and takes a moment to shut it down, so a session that
 * follows right after another one has to wait for its turn.
 */
private object EngineSlot {
    private var owner: TryOnSession? = null
    private var next: TryOnSession? = null

    fun request(session: TryOnSession) {
        if (owner != null) {
            next = session
            return
        }
        owner = session
        session.startEngine()
    }

    fun free(session: TryOnSession) {
        if (owner !== session) return
        owner = null
        val waiting = next ?: return
        next = null
        request(waiting)
    }
}
