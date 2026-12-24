package id.my.ansthelabel.ansthelabel

import android.Manifest.permission.CAMERA
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.net.Uri
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** Android side of `lib/services/try_on_service.dart`. */
class TryOnPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener,
    DefaultLifecycleObserver {

    private lateinit var flutter: FlutterPlugin.FlutterPluginBinding
    private lateinit var channel: MethodChannel
    private var activityBinding: ActivityPluginBinding? = null
    private var session: TryOnSession? = null
    private var permissionReply: MethodChannel.Result? = null

    private val activity: Activity? get() = activityBinding?.activity

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        flutter = binding
        channel = MethodChannel(binding.binaryMessenger, "ansthelabel/try_on")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
        (binding.activity as LifecycleOwner).lifecycle.addObserver(this)
    }

    override fun onDetachedFromActivity() {
        stop()
        activityBinding?.let {
            it.removeRequestPermissionsResultListener(this)
            (it.activity as LifecycleOwner).lifecycle.removeObserver(this)
        }
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onStart(owner: LifecycleOwner) {
        session?.resume()
    }

    override fun onStop(owner: LifecycleOwner) {
        session?.pause()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasLicenseKey" -> result.success(BuildConfig.DEEPAR_LICENSE_KEY.isNotEmpty())
            "hasCamera" -> result.success(hasCamera())
            "requestCamera" -> requestCamera(result)
            "openSettings" -> {
                openSettings()
                result.success(null)
            }
            "start" -> start(call, result)
            "resize" -> {
                session?.resize(call.argument<Int>("width")!!, call.argument<Int>("height")!!)
                result.success(null)
            }
            "setColor" -> {
                session?.setColor(call.arguments<List<Double>>()!!)
                result.success(null)
            }
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun start(call: MethodCall, result: MethodChannel.Result) {
        val activity = activity ?: return result.error("no_activity", null, null)
        stop()
        val texture = flutter.textureRegistry.createSurfaceProducer()
        texture.setSize(call.argument<Int>("width")!!, call.argument<Int>("height")!!)
        session = TryOnSession(
            activity = activity,
            texture = texture,
            effect = flutter.flutterAssets.getAssetFilePathByName(call.argument<String>("effect")!!),
            hairCover = flutter.flutterAssets.getAssetFilePathByName(HAIR_COVER),
            roomLight = flutter.flutterAssets.getAssetFilePathByName(ROOM_LIGHT),
            node = call.argument<String>("node")!!,
            color = call.argument<List<Double>>("color")!!,
            send = channel::invokeMethod,
        ).also { it.open() }
        result.success(texture.id())
    }

    private fun stop() {
        session?.close()
        session = null
    }

    private fun hasCamera(): Boolean =
        ContextCompat.checkSelfPermission(flutter.applicationContext, CAMERA) == PERMISSION_GRANTED

    /** Replies `granted`, `denied` (may ask again) or `blocked` (only from the settings app). */
    private fun requestCamera(result: MethodChannel.Result) {
        val activity = activity
        if (hasCamera()) return result.success("granted")
        if (activity == null) return result.success("denied")
        permissionReply?.success("denied")
        permissionReply = result
        ActivityCompat.requestPermissions(activity, arrayOf(CAMERA), CAMERA_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != CAMERA_REQUEST) return false
        val activity = activity
        permissionReply?.success(
            when {
                hasCamera() -> "granted"
                // No answer at all: Android dropped the question.
                grantResults.isEmpty() || activity == null -> "denied"
                ActivityCompat.shouldShowRequestPermissionRationale(activity, CAMERA) -> "denied"
                else -> "blocked"
            },
        )
        permissionReply = null
        return true
    }

    private fun openSettings() {
        val uri = Uri.fromParts("package", flutter.applicationContext.packageName, null)
        activity?.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri))
    }

    private companion object {
        const val CAMERA_REQUEST = 4021
        const val HAIR_COVER = "assets/effects/hair_cover.deepar"
        const val ROOM_LIGHT = "assets/effects/room_light.png"
    }
}
