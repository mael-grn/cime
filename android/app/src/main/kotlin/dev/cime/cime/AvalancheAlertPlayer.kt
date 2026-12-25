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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Gestionnaire natif de l'alerte avalanche :
 * - Écran éteint ou verrouillé : réveil écran + alarme plein écran (AvalancheAlarmActivity)
 *   + son moderne en boucle + longue vibration, puis vraie notification push conservée à l'arrêt.
 * - Écran allumé (dans l'app) : vraie notification push heads-up Android + son moderne + longue
 *   vibration (en parallèle de la popup modale Flutter), notification conservée après arrêt.
 */
object AvalancheAlertPlayer {

    private const val ALARM_CHANNEL_ID = "cime_avalanche_alarm_v2"
    private const val PUSH_CHANNEL_ID = "cime_avalanche_push_v3"
    private const val ALARM_NOTIFICATION_ID = 4002
    private const val PUSH_NOTIFICATION_ID = 4003
    private const val AUTO_STOP_DELAY_MS = 30_000L

    private val mainHandler = Handler(Looper.getMainLooper())
    private var mediaPlayer: MediaPlayer? = null
    private var autoStopRunnable: Runnable? = null
    private var vibrationStartRunnable: Runnable? = null
    private var isAlertActive: Boolean = false
    private var wasLockscreenAlarm: Boolean = false
    private var lastTitle: String = "Zone avalanche · Risque 4/5"
    private var lastBody: String = ""
    private var lastTimeLabel: String = ""

    @Volatile
    var onAlertStoppedListener: (() -> Unit)? = null

    fun triggerAlert(
        context: Context,
        title: String,
        body: String,
        metrics: String,
        message: String,
        riskScale: Int,
    ) {
        val appContext = context.applicationContext
        cancelTimers()

        isAlertActive = true
        lastTitle = title
        lastBody = body
        lastTimeLabel = SimpleDateFormat("HH:mm", Locale.FRANCE).format(Date())

        val lockedOrOff = isScreenOffOrLocked(appContext)
        wasLockscreenAlarm = lockedOrOff

        if (lockedOrOff) {
            wakeScreenBriefly(appContext)
            showFullScreenAlarmNotification(appContext, title, body, metrics, message, riskScale)
            playDedicatedSoundLoop(appContext)
            playLongVibrationLoop(appContext)
        } else {
            // Dans l'application : vraie notification push heads-up sur le téléphone + son + longue vibration.
            // La popup modale Cime est affichée côté Flutter.
            showPushNotification(appContext, headsUp = true)
            playDedicatedSoundLoop(appContext)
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
            title = "Zone avalanche · Risque 4/5",
            body = "Pente 38° · NE · 2 450 m (BERA 3/5 · Test)",
            metrics = "Pente 38° · NE · 2 450 m",
            message = "Vous entrez dans une zone exposée selon le BERA. Évaluez le terrain et adaptez votre itinéraire.",
            riskScale = 4,
        )
    }

    fun stopAndLeaveSummary(context: Context) {
        val appContext = context.applicationContext
        val hadActive = isAlertActive
        val cameFromLockscreen = wasLockscreenAlarm
        stopInternal(appContext)
        if (hadActive && cameFromLockscreen) {
            // Laisse une vraie notification push récapitulative dans la barre après l'alarme plein écran.
            showPushNotification(appContext, headsUp = false)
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
        wasLockscreenAlarm = false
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

    private fun playDedicatedSoundLoop(context: Context) {
        stopSound()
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

        val timings = longArrayOf(0L, 650L, 220L, 900L, 830L)
        val amplitudes = intArrayOf(0, 235, 0, 255, 0)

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

    private fun showFullScreenAlarmNotification(
        context: Context,
        title: String,
        body: String,
        metrics: String,
        message: String,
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
                description = "Alerte plein écran lors de l'entrée en zone avalanche 4/5 ou 5/5"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }

        val alarmIntent = AvalancheAlarmActivity.createIntent(
            context = context,
            title = title,
            metrics = metrics,
            message = message,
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
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(fullScreenPendingIntent)
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .setOngoing(true)
            .setAutoCancel(false)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        @Suppress("DEPRECATION")
        builder.setPriority(Notification.PRIORITY_MAX)

        manager.notify(ALARM_NOTIFICATION_ID, builder.build())
    }

    private fun showPushNotification(context: Context, headsUp: Boolean) {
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
                description = "Notifications push lors de l'entrée en zone avalanche 4/5 ou 5/5"
                // Impulsion minimale pour garantir le bandeau heads-up Android (son géré par MediaPlayer).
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

        val pushText = if (lastTimeLabel.isNotEmpty() && lastBody.isNotEmpty()) {
            "$lastTimeLabel · $lastBody"
        } else {
            lastBody
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, PUSH_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_cime)
            .setContentTitle(lastTitle)
            .setContentText(pushText)
            .setStyle(Notification.BigTextStyle().bigText(pushText))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setOnlyAlertOnce(!headsUp)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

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
