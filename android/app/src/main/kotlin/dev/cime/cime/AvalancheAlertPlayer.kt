// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

package dev.cime.cime

import android.Manifest
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

/**
 * Gestionnaire natif de l'alerte avalanche :
 * - Son d'alerte moderne en boucle + longue vibration haute intensité
 * - Bouton « Arrêter » directement dans la notification système
 * - Écran éteint/verrouillé : réveil plein écran rouge (AvalancheAlarmActivity),
 *   puis notification simple conservée à l'arrêt.
 */
object AvalancheAlertPlayer {

    private const val ALARM_CHANNEL_ID = "cime_avalanche_alarm_v2"
    private const val PUSH_CHANNEL_ID = "cime_avalanche_push_v3"
    private const val ALARM_NOTIFICATION_ID = 4002
    private const val PUSH_NOTIFICATION_ID = 4003
    private const val STOP_ACTION_REQUEST_CODE = 4004
    private const val AUTO_STOP_DELAY_MS = 30_000L

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaPlayer: MediaPlayer? = null
    private var autoStopRunnable: Runnable? = null
    private var vibrationStartRunnable: Runnable? = null
    private var isAlertActive: Boolean = false
    private var lastTitle: String = "Vous êtes dans une zone à risque d'avalanche"
    private var lastRiskLabel: String = "Risque 4/5 · Fort"
    private var lastRiskScale: Int = 4

    @Volatile
    var onAlertStoppedListener: (() -> Unit)? = null

    fun triggerAlert(
        context: Context,
        title: String,
        body: String,
        riskScale: Int = 4,
        volume: Float = 1.0f,
    ) {
        val appContext = context.applicationContext
        val clampedVolume = volume.coerceIn(0f, 1f)
        cancelTimers()

        isAlertActive = true
        lastTitle = title
        lastRiskLabel = body
        lastRiskScale = riskScale.coerceIn(1, 5)

        val lockedOrOff = isScreenOffOrLocked(appContext)
        if (lockedOrOff) {
            wakeScreenBriefly(appContext)
            showFullScreenAlarmNotification(appContext, title, body, lastRiskScale)
            playDedicatedSoundLoop(appContext, clampedVolume)
            playLongVibrationLoop(appContext)
        } else {
            showPushNotification(appContext, headsUp = true, showStopAction = true)
            playDedicatedSoundLoop(appContext, clampedVolume)
            val vibTask = Runnable {
                if (isAlertActive) {
                    playLongVibrationLoop(appContext)
                }
            }
            vibrationStartRunnable = vibTask
            mainHandler.postDelayed(vibTask, 90L)
        }

        val stopTask = Runnable { stopAndLeaveSummary(appContext) }
        autoStopRunnable = stopTask
        mainHandler.postDelayed(stopTask, AUTO_STOP_DELAY_MS)
    }

    fun previewAlert(context: Context) {
        triggerAlert(
            context = context,
            title = "Vous êtes dans une zone à risque d'avalanche",
            body = "Risque 4/5 · Fort",
            volume = 1.0f,
        )
    }

    fun stopAndLeaveSummary(context: Context) {
        val appContext = context.applicationContext
        val hadActive = isAlertActive
        stopInternal(appContext)
        if (hadActive) {
            // Laisse la notification propre sans bouton « Arrêter » une fois l'alerte stoppée.
            showPushNotification(appContext, headsUp = false, showStopAction = false)
        }
        mainHandler.post { onAlertStoppedListener?.invoke() }
    }

    fun stopQuietly(context: Context) {
        stopInternal(context.applicationContext)
    }

    fun canUseFullScreenIntent(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return true
        return manager.canUseFullScreenIntent()
    }

    fun openFullScreenIntentSettings(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        try {
            val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                data = Uri.parse("package:${context.packageName}")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun isScreenOffOrLocked(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val screenOff = pm != null && !pm.isInteractive
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val locked = km != null && km.isKeyguardLocked
        return screenOff || locked
    }

    private fun stopInternal(context: Context) {
        isAlertActive = false
        cancelTimers()
        stopSound()
        getSystemVibrator(context)?.cancel()
        AvalancheAlarmActivity.closeIfOpen()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        manager?.cancel(ALARM_NOTIFICATION_ID)
    }

    private fun cancelTimers() {
        autoStopRunnable?.let { mainHandler.removeCallbacks(it) }
        autoStopRunnable = null
        vibrationStartRunnable?.let { mainHandler.removeCallbacks(it) }
        vibrationStartRunnable = null
    }

    private fun wakeScreenBriefly(context: Context) {
        try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            @Suppress("DEPRECATION")
            val wl = pm.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "cime:avalanche_alarm_wake",
            )
            wl.acquire(5_000L)
        } catch (_: Exception) {
        }
    }

    private fun playDedicatedSoundLoop(context: Context, volume: Float = 1.0f) {
        stopSound()
        if (volume <= 0.001f) return
        try {
            val afd = context.resources.openRawResourceFd(R.raw.avalanche_alert) ?: return
            val player = MediaPlayer()
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            player.setAudioAttributes(attrs)
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.isLooping = true
            player.setVolume(volume, volume)
            player.setOnErrorListener { mp, _, _ ->
                mp.release()
                if (mediaPlayer === mp) {
                    mediaPlayer = null
                }
                true
            }
            player.prepare()
            mediaPlayer = player
            player.start()
        } catch (_: Exception) {
            stopSound()
        }
    }

    private fun stopSound() {
        val player = mediaPlayer ?: return
        mediaPlayer = null
        try {
            if (player.isPlaying) {
                player.stop()
            }
        } catch (_: Exception) {
        }
        try {
            player.release()
        } catch (_: Exception) {
        }
    }

    private fun playLongVibrationLoop(context: Context) {
        val vibrator = getSystemVibrator(context) ?: return
        if (!vibrator.hasVibrator()) return

        val timings = longArrayOf(0L, 650L, 220L, 900L, 700L)
        val amplitudes = intArrayOf(0, 240, 0, 255, 0)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val effect = if (vibrator.hasAmplitudeControl()) {
                VibrationEffect.createWaveform(timings, amplitudes, 0)
            } else {
                VibrationEffect.createWaveform(timings, 0)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val vibAttrs = VibrationAttributes.Builder()
                    .setUsage(VibrationAttributes.USAGE_ALARM)
                    .build()
                vibrator.vibrate(effect, vibAttrs)
            } else {
                val audioAttrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                @Suppress("DEPRECATION")
                vibrator.vibrate(effect, audioAttrs)
            }
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, 0)
        }
    }

    private fun buildStopAction(context: Context): Notification.Action {
        val stopIntent = Intent(context, AvalancheAlertActionReceiver::class.java).apply {
            action = AvalancheAlertActionReceiver.ACTION_STOP_ALERT
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val stopPendingIntent = PendingIntent.getBroadcast(
            context,
            STOP_ACTION_REQUEST_CODE,
            stopIntent,
            pendingFlags,
        )
        return Notification.Action.Builder(
            null as android.graphics.drawable.Icon?,
            "Arrêter",
            stopPendingIntent,
        ).build()
    }

    private fun showFullScreenAlarmNotification(
        context: Context,
        title: String,
        riskLabel: String,
        riskScale: Int,
    ) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(ALARM_CHANNEL_ID) == null
        ) {
            val channel = NotificationChannel(
                ALARM_CHANNEL_ID,
                "Alarme zone avalanche",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Alerte plein écran en zone à risque d'avalanche"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }

        val alarmIntent = AvalancheAlarmActivity.createIntent(
            context = context,
            title = title,
            riskLabel = riskLabel,
            riskScale = riskScale,
        )
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val fullScreenPendingIntent = PendingIntent.getActivity(
            context,
            ALARM_NOTIFICATION_ID,
            alarmIntent,
            pendingFlags,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, ALARM_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_cime)
            .setContentTitle(title)
            .setContentText(riskLabel)
            .setContentIntent(fullScreenPendingIntent)
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .setOngoing(true)
            .setAutoCancel(false)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(buildStopAction(context))

        @Suppress("DEPRECATION")
        builder.setPriority(Notification.PRIORITY_MAX)

        manager.notify(ALARM_NOTIFICATION_ID, builder.build())
    }

    private fun showPushNotification(
        context: Context,
        headsUp: Boolean,
        showStopAction: Boolean,
    ) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(PUSH_CHANNEL_ID) == null
        ) {
            val channel = NotificationChannel(
                PUSH_CHANNEL_ID,
                "Alertes zone avalanche",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Notifications en zone à risque d'avalanche"
                setSound(null, null)
                enableVibration(true)
                vibrationPattern = longArrayOf(0L, 1L)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val pendingIntent = PendingIntent.getActivity(
            context,
            PUSH_NOTIFICATION_ID,
            openAppIntent,
            pendingFlags,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, PUSH_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_cime)
            .setContentTitle(lastTitle)
            .setContentText(lastRiskLabel)
            .setContentIntent(pendingIntent)
            .setAutoCancel(!showStopAction)
            .setOngoing(showStopAction)
            .setOnlyAlertOnce(!headsUp)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        if (showStopAction) {
            builder.addAction(buildStopAction(context))
        }

        @Suppress("DEPRECATION")
        builder.setPriority(
            if (headsUp) Notification.PRIORITY_HIGH else Notification.PRIORITY_DEFAULT,
        )

        manager.notify(PUSH_NOTIFICATION_ID, builder.build())
    }

    private fun getSystemVibrator(context: Context): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }
}
