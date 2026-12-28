// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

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
