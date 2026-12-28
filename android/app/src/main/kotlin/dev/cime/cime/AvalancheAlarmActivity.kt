// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

package dev.cime.cime

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Écran d'alerte avalanche plein écran (fonctionne écran éteint / verrouillé) :
 * fond rouge plein, grande icône officielle BERA (risque 4 ou 5) en haut,
 * titre en gras + niveau de risque en dessous, et bouton secondaire plein tout en bas.
 */
class AvalancheAlarmActivity : Activity() {

    private var beraImageView: ImageView? = null
    private var titleView: TextView? = null
    private var riskView: TextView? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureLockscreenWindow()
        activeInstance = this
        setContentView(buildContentView())
        bindIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bindIntent(intent)
    }

    override fun onDestroy() {
        if (activeInstance === this) {
            activeInstance = null
        }
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        dismissAlarm()
    }

    private fun configureLockscreenWindow() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            @Suppress("DEPRECATION")
            window.setDecorFitsSystemWindows(false)
        }
    }

    private fun buildContentView(): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#DC2626"))
        }

        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), dp(48), dp(28), dp(48))
        }

        val topSpacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
        }

        val beraIcon = ImageView(this).apply {
            scaleType = ImageView.ScaleType.FIT_CENTER
            adjustViewBounds = true
            layoutParams = LinearLayout.LayoutParams(dp(220), dp(160))
        }
        beraImageView = beraIcon

        val title = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
            letterSpacing = -0.015f
            setLineSpacing(dp(4).toFloat(), 1.0f)
            gravity = Gravity.CENTER
            textAlignment = View.TEXT_ALIGNMENT_CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(28) }
        }
        titleView = title

        val risk = TextView(this).apply {
            setTextColor(Color.parseColor("#EBFFFFFF"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER
            textAlignment = View.TEXT_ALIGNMENT_CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) }
        }
        riskView = risk

        val bottomSpacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
        }

        // Bouton secondaire couleur pleine identique à CimeButtonVariant.secondary
        val stopButton = TextView(this).apply {
            text = "ARRÊTER"
            setTextColor(Color.parseColor("#0A0D14"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            letterSpacing = 0.05f
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(999).toFloat()
                setColor(Color.parseColor("#F3F5F8"))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(56),
            )
            setOnClickListener { dismissAlarm() }
        }

        column.addView(topSpacer)
        column.addView(beraIcon)
        column.addView(title)
        column.addView(risk)
        column.addView(bottomSpacer)
        column.addView(stopButton)

        root.addView(
            column,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        return root
    }

    private fun bindIntent(intent: Intent?) {
        val title = intent?.getStringExtra(EXTRA_TITLE)
            ?: "Vous êtes dans une zone à risque d'avalanche"
        val riskLabel = intent?.getStringExtra(EXTRA_RISK_LABEL) ?: "Risque 4/5 · Fort"
        val riskScale = (intent?.getIntExtra(EXTRA_RISK_SCALE, 4) ?: 4).coerceIn(1, 5)

        val drawableRes = if (riskScale >= 5) {
            R.drawable.ic_bera_risk_5
        } else {
            R.drawable.ic_bera_risk_4
        }
        beraImageView?.setImageResource(drawableRes)
        titleView?.text = title
        riskView?.text = riskLabel
    }

    private fun dismissAlarm() {
        AvalancheAlertPlayer.stopAndLeaveSummary(applicationContext)
        finish()
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics,
        ).toInt()
    }

    companion object {
        const val EXTRA_TITLE = "avalanche_title"
        const val EXTRA_RISK_LABEL = "avalanche_risk_label"
        const val EXTRA_RISK_SCALE = "avalanche_risk_scale"

        @Volatile
        private var activeInstance: AvalancheAlarmActivity? = null

        fun createIntent(
            context: Context,
            title: String,
            riskLabel: String,
            riskScale: Int,
        ): Intent {
            return Intent(context, AvalancheAlarmActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_RISK_LABEL, riskLabel)
                putExtra(EXTRA_RISK_SCALE, riskScale)
            }
        }

        fun closeIfOpen() {
            activeInstance?.let { activity ->
                activity.runOnUiThread {
                    if (!activity.isFinishing && !activity.isDestroyed) {
                        activity.finish()
                    }
                }
            }
        }
    }
}
