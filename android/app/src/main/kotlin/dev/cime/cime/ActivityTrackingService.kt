// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

package dev.cime.cime

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/**
 * Service de premier plan (type location) maintenant l'enregistrement GPS actif
 * en arrière-plan, sur l'écran d'accueil, dans d'autres applications ou écran éteint.
 *
 * Publie une notification en direct compatible Android 16 Live Updates
 * (Promoted Ongoing Notification avec pilule persistante dans la barre d'état).
 */
class ActivityTrackingService : Service() {

    private var elapsedMs: Long = 0L
    private var distanceText: String = "0 m"
    private var gainText: String = "+0 m"
    private var lossText: String = "-0 m"
    private var maxSpeedText: String = "0 km/h"
    private var isPaused: Boolean = false
    private var isForegroundStarted: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                readExtras(intent)
                ensureChannel()
                val notification = buildNotification()
                startForegroundCompat(notification)
                isForegroundStarted = true
            }

            ACTION_UPDATE -> {
                readExtras(intent)
                ensureChannel()
                val notification = buildNotification()
                if (!isForegroundStarted) {
                    startForegroundCompat(notification)
                    isForegroundStarted = true
                } else {
                    notificationManager().notify(NOTIFICATION_ID, notification)
                }
            }

            ACTION_TOGGLE_PAUSE -> {
                mainHandler.post { onTogglePauseListener?.invoke() }
            }

            ACTION_STOP -> {
                stopForegroundCompat()
                isForegroundStarted = false
                stopSelf()
                return START_NOT_STICKY
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        isForegroundStarted = false
        super.onDestroy()
    }

    private fun readExtras(intent: Intent) {
        elapsedMs = intent.getLongExtra(EXTRA_ELAPSED_MS, elapsedMs).coerceAtLeast(0L)
        distanceText = intent.getStringExtra(EXTRA_DISTANCE_TEXT) ?: distanceText
        gainText = intent.getStringExtra(EXTRA_GAIN_TEXT) ?: gainText
        lossText = intent.getStringExtra(EXTRA_LOSS_TEXT) ?: lossText
        maxSpeedText = intent.getStringExtra(EXTRA_MAX_SPEED_TEXT) ?: maxSpeedText
        isPaused = intent.getBooleanExtra(EXTRA_IS_PAUSED, isPaused)
    }

    private fun notificationManager(): NotificationManager {
        return getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = notificationManager()
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return

        // IMPORTANCE_DEFAULT requis par Android 16 pour la promotion en Live Update
        // (son et vibration désactivés pour des mises à jour silencieuses).
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Suivi d'activité",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Suivi en direct de l'activité en cours (durée, distance, D+)"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        notificationManager().cancel(NOTIFICATION_ID)
    }

    private fun buildNotification(): Notification {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val toggleIntent = Intent(this, ActivityTrackingService::class.java).apply {
            action = ACTION_TOGGLE_PAUSE
        }
        val togglePendingIntent = PendingIntent.getService(
            this,
            1,
            toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val title = if (isPaused) {
            "Activité en pause · ${formatDuration(elapsedMs)}"
        } else {
            "Activité en cours"
        }
        val compactMetrics = "$distanceText · $gainText · $lossText · $maxSpeedText"
        val expandedMetrics = "Distance : $distanceText  ·  D+ : $gainText\n" +
            "D- : $lossText  ·  Vitesse max : $maxSpeedText"
        val toggleLabel = if (isPaused) "Reprendre" else "Pause"

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_cime)
            .setContentTitle(title)
            .setContentText(compactMetrics)
            .setStyle(Notification.BigTextStyle().bigText(expandedMetrics))
            .setContentIntent(contentIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    Notification.CATEGORY_WORKOUT
                } else {
                    Notification.CATEGORY_PROGRESS
                },
            )
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(
                Notification.Action.Builder(
                    null as android.graphics.drawable.Icon?,
                    toggleLabel,
                    togglePendingIntent,
                ).build(),
            )

        if (isPaused) {
            builder
                .setShowWhen(false)
                .setUsesChronometer(false)
        } else {
            val baseWallClockMs = System.currentTimeMillis() - elapsedMs
            builder
                .setWhen(baseWallClockMs)
                .setShowWhen(true)
                .setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(false)
            }
        }

        // Android 16 (API 36) Live Updates : pilule persistante dans la barre d'état.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            val extras = Bundle().apply {
                putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true)
            }
            builder.addExtras(extras)
            if (isPaused) {
                builder.setShortCriticalText("Pause")
            }
        }

        return builder.build()
    }

    private fun formatDuration(durationMs: Long): String {
        val totalSeconds = (durationMs / 1000L).coerceAtLeast(0L)
        val hours = totalSeconds / 3600L
        val minutes = (totalSeconds % 3600L) / 60L
        val seconds = totalSeconds % 60L
        return if (hours > 0L) {
            String.format("%d:%02d:%02d", hours, minutes, seconds)
        } else {
            String.format("%02d:%02d", minutes, seconds)
        }
    }

    companion object {
        const val CHANNEL_ID = "cime_activity_live"
        const val NOTIFICATION_ID = 4001

        const val ACTION_START = "dev.cime.cime.action.ACTIVITY_START"
        const val ACTION_UPDATE = "dev.cime.cime.action.ACTIVITY_UPDATE"
        const val ACTION_TOGGLE_PAUSE = "dev.cime.cime.action.ACTIVITY_TOGGLE_PAUSE"
        const val ACTION_STOP = "dev.cime.cime.action.ACTIVITY_STOP"

        const val EXTRA_ELAPSED_MS = "elapsed_ms"
        const val EXTRA_DISTANCE_TEXT = "distance_text"
        const val EXTRA_GAIN_TEXT = "gain_text"
        const val EXTRA_LOSS_TEXT = "loss_text"
        const val EXTRA_MAX_SPEED_TEXT = "max_speed_text"
        const val EXTRA_IS_PAUSED = "is_paused"
        private const val EXTRA_REQUEST_PROMOTED_ONGOING =
            "android.requestPromotedOngoing"

        private val mainHandler = Handler(Looper.getMainLooper())

        @Volatile
        var onTogglePauseListener: (() -> Unit)? = null

        fun dispatch(
            context: Context,
            action: String,
            elapsedMs: Long = 0L,
            distanceText: String = "0 m",
            gainText: String = "+0 m",
            lossText: String = "-0 m",
            maxSpeedText: String = "0 km/h",
            isPaused: Boolean = false,
        ) {
            val intent = Intent(context, ActivityTrackingService::class.java).apply {
                this.action = action
                putExtra(EXTRA_ELAPSED_MS, elapsedMs)
                putExtra(EXTRA_DISTANCE_TEXT, distanceText)
                putExtra(EXTRA_GAIN_TEXT, gainText)
                putExtra(EXTRA_LOSS_TEXT, lossText)
                putExtra(EXTRA_MAX_SPEED_TEXT, maxSpeedText)
                putExtra(EXTRA_IS_PAUSED, isPaused)
            }
            if (action == ACTION_START && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
    }
}
