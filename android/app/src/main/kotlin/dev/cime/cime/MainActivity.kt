// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

package dev.cime.cime

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import kotlin.math.sqrt
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingNotifPermissionResult: MethodChannel.Result? = null
    private var activityChannel: MethodChannel? = null
    private var avalancheChannel: MethodChannel? = null
    private var bugReportChannel: MethodChannel? = null
    private var shakeListener: SensorEventListener? = null
    private var shakeDetectionEnabled: Boolean = false
    private var lastShakePeakMs: Long = 0L
    private var lastShakeTriggerMs: Long = 0L
    private var shakePeakCount: Int = 0
    private var gForceListener: SensorEventListener? = null
    private var gForceFiltered: Double = 1.0
    private var gForceLastUpdateMs: Long = 0L
    private var gForceLastAmplitude: Int = 0
    private var gForceDeadzone: Double = 1.25
    private var gForceMax: Double = 2.5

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
                when (call.method) {
                    "progressiveTick" -> {
                        val ratio = (call.argument<Double>("ratio") ?: 0.5).coerceIn(0.0, 1.0)
                        result.success(playProgressiveTick(ratio))
                    }
                    "speedPulse" -> {
                        val level = (call.argument<Int>("level") ?: 1).coerceIn(1, 2)
                        result.success(playSpeedPulse(level))
                    }
                    "startGForceHaptics" -> {
                        val maxG = (call.argument<Double>("maxG") ?: 2.5).coerceIn(1.5, 5.0)
                        val deadzoneG = (call.argument<Double>("deadzoneG") ?: 1.25).coerceIn(1.05, 1.8)
                        result.success(startGForceHaptics(maxG, deadzoneG))
                    }
                    "stopGForceHaptics" -> {
                        stopGForceHaptics()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        val trackingChannel = MethodChannel(messenger, "dev.cime.cime/activity_tracking")
        activityChannel = trackingChannel
        trackingChannel.setMethodCallHandler(::handleActivityTrackingCall)
        ActivityTrackingService.onTogglePauseListener = {
            trackingChannel.invokeMethod("onTogglePause", null)
        }

        MethodChannel(messenger, "dev.cime.cime/download_notification")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "showProgress" -> {
                        val title = call.argument<String>("title") ?: "Téléchargement hors-ligne"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val progress = (call.argument<Int>("progress") ?: 0).coerceIn(0, 100)
                        val indeterminate = call.argument<Boolean>("indeterminate") ?: false
                        showDownloadNotification(title, subtitle, progress, indeterminate, ongoing = true)
                        result.success(true)
                    }
                    "showComplete" -> {
                        val title = call.argument<String>("title") ?: "Téléchargement terminé"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        showDownloadNotification(title, subtitle, 100, false, ongoing = false)
                        result.success(true)
                    }
                    "cancel" -> {
                        cancelDownloadNotification()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        val alertChannel = MethodChannel(messenger, "dev.cime.cime/avalanche_alert")
        avalancheChannel = alertChannel
        AvalancheAlertPlayer.onAlertStoppedListener = {
            alertChannel.invokeMethod("onAlertStopped", null)
        }
        alertChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "triggerAlert" -> {
                    val title = call.argument<String>("title")
                        ?: "Vous êtes dans une zone à risque d'avalanche"
                    val body = call.argument<String>("body") ?: "Risque 4/5 · Fort"
                    val riskScale = call.argument<Int>("riskScale") ?: 4
                    val volume = (call.argument<Number>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
                    AvalancheAlertPlayer.triggerAlert(
                        context = applicationContext,
                        title = title,
                        body = body,
                        riskScale = riskScale,
                        volume = volume,
                    )
                    result.success(true)
                }
                "previewAlert" -> {
                    AvalancheAlertPlayer.previewAlert(applicationContext)
                    result.success(true)
                }
                "stopAlert" -> {
                    AvalancheAlertPlayer.stopAndLeaveSummary(applicationContext)
                    result.success(true)
                }
                "canUseFullScreenIntent" -> {
                    result.success(AvalancheAlertPlayer.canUseFullScreenIntent(applicationContext))
                }
                "openFullScreenIntentSettings" -> {
                    AvalancheAlertPlayer.openFullScreenIntentSettings(applicationContext)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        val bugChannel = MethodChannel(messenger, "dev.cime.cime/bug_report")
        bugReportChannel = bugChannel
        bugChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    result.success(if (url != null) openExternalUrl(url) else false)
                }
                "setShakeDetectionEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    shakeDetectionEnabled = enabled
                    if (enabled) startShakeDetector() else stopShakeDetector()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        if (shakeDetectionEnabled) startShakeDetector()
    }

    override fun onPause() {
        stopShakeDetector()
        super.onPause()
    }

    override fun onDestroy() {
        stopShakeDetector()
        bugReportChannel = null
        stopGForceHaptics()
        AvalancheAlertPlayer.onAlertStoppedListener = null
        AvalancheAlertPlayer.stopQuietly(applicationContext)
        avalancheChannel = null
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

    private fun playSpeedPulse(level: Int): Boolean {
        val vibrator = getSystemVibrator() ?: return false
        if (!vibrator.hasVibrator()) return false

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val timings: LongArray
            val amplitudes: IntArray
            when (level) {
                1 -> {
                    // Palier 1 : double pulsation franche et texturée
                    timings = longArrayOf(0, 75, 35, 50)
                    amplitudes = intArrayOf(0, 175, 0, 120)
                }
                else -> {
                    // Palier fort : vibration beaucoup plus longue et puissante avec texture
                    timings = longArrayOf(0, 260, 45, 220)
                    amplitudes = intArrayOf(0, 255, 0, 235)
                }
            }
            val effect = if (vibrator.hasAmplitudeControl()) {
                VibrationEffect.createWaveform(timings, amplitudes, -1)
            } else {
                VibrationEffect.createWaveform(timings, -1)
            }
            vibrator.vibrate(effect)
            return true
        }

        return false
    }

    private fun startGForceHaptics(maxG: Double, deadzoneG: Double): Boolean {
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return false
        val accel = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return false
        val vibrator = getSystemVibrator() ?: return false
        if (!vibrator.hasVibrator()) return false

        gForceMax = maxG
        gForceDeadzone = deadzoneG
        if (gForceListener != null) return true

        gForceFiltered = 1.0
        gForceLastUpdateMs = 0L
        gForceLastAmplitude = 0

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                val ax = event.values[0].toDouble()
                val ay = event.values[1].toDouble()
                val az = event.values[2].toDouble()
                val rawG = sqrt(ax * ax + ay * ay + az * az) / 9.80665
                // Filtre passe-bas (~180 ms) pour ignorer les chocs brefs et garder les vrais appuis
                gForceFiltered = gForceFiltered * 0.82 + rawG * 0.18

                val now = SystemClock.elapsedRealtime()
                if (now - gForceLastUpdateMs < 90L) return

                if (gForceFiltered <= gForceDeadzone) {
                    if (gForceLastAmplitude != 0) {
                        gForceLastAmplitude = 0
                        gForceLastUpdateMs = now
                        vibrator.cancel()
                    }
                    return
                }

                val span = (gForceMax - gForceDeadzone).coerceAtLeast(0.25)
                val ratio = ((gForceFiltered - gForceDeadzone) / span).coerceIn(0.0, 1.0)
                val targetAmp = (28 + (ratio * 227).toInt()).coerceIn(28, 255)

                // Ne réémet que si l'amplitude varie sensiblement -> vraie vibration continue sans à-coups
                if (gForceLastAmplitude != 0 && kotlin.math.abs(targetAmp - gForceLastAmplitude) < 14) {
                    return
                }

                gForceLastUpdateMs = now
                gForceLastAmplitude = targetAmp
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && vibrator.hasAmplitudeControl()) {
                    val effect = VibrationEffect.createWaveform(
                        longArrayOf(0L, 1000L),
                        intArrayOf(0, targetAmp),
                        0,
                    )
                    vibrator.vibrate(effect)
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val effect = VibrationEffect.createWaveform(longArrayOf(0L, 1000L), 0)
                    vibrator.vibrate(effect)
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        gForceListener = listener
        sensorManager.registerListener(listener, accel, SensorManager.SENSOR_DELAY_GAME)
        return true
    }

    private fun stopGForceHaptics() {
        val listener = gForceListener ?: return
        gForceListener = null
        gForceLastAmplitude = 0
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        sensorManager?.unregisterListener(listener)
        getSystemVibrator()?.cancel()
    }

    private fun openExternalUrl(url: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun startShakeDetector() {
        if (shakeListener != null) return
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val accel = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return

        shakePeakCount = 0
        lastShakePeakMs = 0L

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                val ax = event.values[0].toDouble()
                val ay = event.values[1].toDouble()
                val az = event.values[2].toDouble()
                val gForce = sqrt(ax * ax + ay * ay + az * az) / 9.80665
                if (gForce < 2.35) return

                val now = SystemClock.elapsedRealtime()
                if (now - lastShakeTriggerMs < 2000L) return
                if (now - lastShakePeakMs < 120L) return

                if (now - lastShakePeakMs > 650L) {
                    shakePeakCount = 1
                } else {
                    shakePeakCount += 1
                }
                lastShakePeakMs = now

                if (shakePeakCount >= 2) {
                    shakePeakCount = 0
                    lastShakeTriggerMs = now
                    runOnUiThread {
                        bugReportChannel?.invokeMethod("onShakeDetected", null)
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        shakeListener = listener
        sensorManager.registerListener(listener, accel, SensorManager.SENSOR_DELAY_UI)
    }

    private fun stopShakeDetector() {
        val listener = shakeListener ?: return
        shakeListener = null
        shakePeakCount = 0
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        sensorManager?.unregisterListener(listener)
    }

    private fun showDownloadNotification(
        title: String,
        subtitle: String,
        progress: Int,
        indeterminate: Boolean,
        ongoing: Boolean,
    ) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val channelId = "cime_offline_downloads"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Téléchargements hors-ligne",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Progression du téléchargement des cartes et prévisions neige"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pendingIntent = PendingIntent.getActivity(this, 4001, launchIntent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(pendingIntent)
            .setOngoing(ongoing)
            .setOnlyAlertOnce(true)
            .setAutoCancel(!ongoing)
        if (ongoing) {
            builder.setProgress(100, progress, indeterminate)
        } else {
            builder
                .setSmallIcon(android.R.drawable.stat_sys_download_done)
                .setProgress(0, 0, false)
        }
        manager.notify(4001, builder.build())
    }

    private fun cancelDownloadNotification() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        manager.cancel(4001)
    }
}
