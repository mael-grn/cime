package dev.cime.cime

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingNotifPermissionResult: MethodChannel.Result? = null
    private var activityChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Supprime immédiatement l'écran splash système Android 12+ dès que
        // la première frame Flutter est prête (aucun affichage d'icône intermédiaire).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splashScreenView ->
                splashScreenView.remove()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "dev.cime.cime/dynamic_color")
            .setMethodCallHandler { call, result ->
                if (call.method == "getAccentTones") {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val tones = listOf(
                            getColor(android.R.color.system_accent1_100),
                            getColor(android.R.color.system_accent1_200),
                            getColor(android.R.color.system_accent1_300),
                            getColor(android.R.color.system_accent1_400),
                            getColor(android.R.color.system_accent1_500),
                            getColor(android.R.color.system_accent1_600),
                            getColor(android.R.color.system_accent1_700),
                            getColor(android.R.color.system_accent1_800),
                        )
                        result.success(tones)
                    } else {
                        result.success(null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(messenger, "dev.cime.cime/haptics")
            .setMethodCallHandler { call, result ->
                if (call.method == "progressiveTick") {
                    val ratio = (call.argument<Double>("ratio") ?: 0.5).coerceIn(0.0, 1.0)
                    result.success(playProgressiveTick(ratio))
                } else {
                    result.notImplemented()
                }
            }

        val trackingChannel = MethodChannel(messenger, "dev.cime.cime/activity_tracking")
        activityChannel = trackingChannel
        trackingChannel.setMethodCallHandler(::handleActivityTrackingCall)
        ActivityTrackingService.onTogglePauseListener = {
            trackingChannel.invokeMethod("onTogglePause", null)
        }
    }

    override fun onDestroy() {
        ActivityTrackingService.onTogglePauseListener = null
        activityChannel = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotifPermissionResult?.success(granted)
            pendingNotifPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun handleActivityTrackingCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestNotificationPermission" -> requestNotificationPermission(result)
            "startTracking" -> {
                ActivityTrackingService.dispatch(
                    context = applicationContext,
                    action = ActivityTrackingService.ACTION_START,
                    elapsedMs = (call.argument<Number>("elapsedMs") ?: 0L).toLong(),
                    distanceText = call.argument<String>("distanceText") ?: "0 m",
                    gainText = call.argument<String>("gainText") ?: "+0 m",
                    lossText = call.argument<String>("lossText") ?: "-0 m",
                    maxSpeedText = call.argument<String>("maxSpeedText") ?: "0 km/h",
                    isPaused = call.argument<Boolean>("isPaused") ?: false,
                )
                result.success(null)
            }

            "updateTracking" -> {
                ActivityTrackingService.dispatch(
                    context = applicationContext,
                    action = ActivityTrackingService.ACTION_UPDATE,
                    elapsedMs = (call.argument<Number>("elapsedMs") ?: 0L).toLong(),
                    distanceText = call.argument<String>("distanceText") ?: "0 m",
                    gainText = call.argument<String>("gainText") ?: "+0 m",
                    lossText = call.argument<String>("lossText") ?: "-0 m",
                    maxSpeedText = call.argument<String>("maxSpeedText") ?: "0 km/h",
                    isPaused = call.argument<Boolean>("isPaused") ?: false,
                )
                result.success(null)
            }

            "stopTracking" -> {
                ActivityTrackingService.dispatch(
                    context = applicationContext,
                    action = ActivityTrackingService.ACTION_STOP,
                )
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val alreadyGranted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (alreadyGranted) {
            result.success(true)
            return
        }
        if (pendingNotifPermissionResult != null) {
            result.success(false)
            return
        }
        pendingNotifPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQ_POST_NOTIFICATIONS,
        )
    }

    companion object {
        private const val REQ_POST_NOTIFICATIONS = 4101
    }

    private fun getSystemVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun playProgressiveTick(ratio: Double): Boolean {
        val vibrator = getSystemVibrator() ?: return false
        if (!vibrator.hasVibrator()) return false

        // Courbe perceptive continue (très douce en bas, franche en haut, sans palier)
        val shaped = (0.08 + 0.92 * (ratio * ratio * 0.65 + ratio * 0.35)).coerceIn(0.08, 1.0)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            vibrator.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_TICK)
        ) {
            val effect = VibrationEffect.startComposition()
                .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, shaped.toFloat())
                .compose()
            vibrator.vibrate(effect)
            return true
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && vibrator.hasAmplitudeControl()) {
            val amplitude = (16 + (shaped * 239).toInt()).coerceIn(16, 255)
            val durationMs = (5L + (ratio * 9.0).toLong()).coerceIn(5L, 14L)
            vibrator.vibrate(VibrationEffect.createOneShot(durationMs, amplitude))
            return true
        }

        return false
    }
}
