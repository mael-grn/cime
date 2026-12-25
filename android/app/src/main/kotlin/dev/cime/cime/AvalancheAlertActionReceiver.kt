package dev.cime.cime

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Récepteur natif déclenché depuis le bouton « Arrêter » de la notification système
 * d'alerte avalanche.
 */
class AvalancheAlertActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == ACTION_STOP_ALERT) {
            AvalancheAlertPlayer.stopAndLeaveSummary(context.applicationContext)
        }
    }

    companion object {
        const val ACTION_STOP_ALERT = "dev.cime.cime.action.STOP_AVALANCHE_ALERT"
    }
}
