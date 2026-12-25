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
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Écran d'alerte avalanche plein écran, capable de réveiller l'écran et
 * de s'afficher au-dessus de l'écran de verrouillage comme une alarme.
 * Design minimaliste conforme à DESIGN.md (fond sombre givré, zéro ombre, texte neutre).
 */
class AvalancheAlarmActivity : Activity() {

    private var titleView: TextView? = null
    private var subtitleView: TextView? = null
    private var metricsView: TextView? = null
    private var messageView: TextView? = null
    private var badgeContainer: FrameLayout? = null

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
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
    }

    private fun buildContentView(): View {
        val root = FrameLayout(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    Color.parseColor("#070B12"),
                    Color.parseColor("#0C1E3E"),
                    Color.parseColor("#070B12"),
                ),
            )
        }

        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), dp(88), dp(28), dp(48))
        }

        val badge = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(56), dp(56))
        }
        val badgeIcon = TextView(this).apply {
            text = "!"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        }
        badge.addView(badgeIcon)
        badgeContainer = badge

        val title = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 30f)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            letterSpacing = -0.02f
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(24) }
        }
        titleView = title

        val subtitle = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(8) }
        }
        subtitleView = subtitle

        val metrics = TextView(this).apply {
            setTextColor(Color.parseColor("#A6B0C0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) }
        }
        metricsView = metrics

        val message = TextView(this).apply {
            setTextColor(Color.parseColor("#A6B0C0"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            setLineSpacing(dp(4).toFloat(), 1.0f)
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(28) }
        }
        messageView = message

        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
        }

        val stopButton = TextView(this).apply {
            text = "ARRÊTER"
            setTextColor(Color.parseColor("#0A0D14"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            letterSpacing = 0.06f
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(999).toFloat()
                setColor(Color.WHITE)
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(56),
            )
            setOnClickListener { dismissAlarm() }
        }

        column.addView(badge)
        column.addView(title)
        column.addView(subtitle)
        column.addView(metrics)
        column.addView(message)
        column.addView(spacer)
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
        val riskScale = intent?.getIntExtra(EXTRA_RISK_SCALE, 4) ?: 4
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Zone avalanche"
        val metrics = intent?.getStringExtra(EXTRA_METRICS) ?: ""
        val message = intent?.getStringExtra(EXTRA_MESSAGE)
            ?: "Vous entrez dans une zone exposée selon le BERA. Évaluez le terrain et adaptez votre itinéraire."

        val isExtreme = riskScale >= 5
        val badgeColor = if (isExtreme) Color.parseColor("#A855F7") else Color.parseColor("#EF4444")
        badgeContainer?.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(16).toFloat()
            setColor(badgeColor)
        }

        titleView?.text = "Zone avalanche"
        subtitleView?.text = if (isExtreme) {
            "Risque estimé 5/5 · Extrême"
        } else {
            "Risque estimé 4/5 · Fort"
        }
        metricsView?.text = if (metrics.isNotEmpty()) metrics else title
        messageView?.text = message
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
        const val EXTRA_METRICS = "avalanche_metrics"
        const val EXTRA_MESSAGE = "avalanche_message"
        const val EXTRA_RISK_SCALE = "avalanche_risk_scale"

        @Volatile
        private var activeInstance: AvalancheAlarmActivity? = null

        fun createIntent(
            context: Context,
            title: String,
            metrics: String,
            message: String,
            riskScale: Int,
        ): Intent {
            return Intent(context, AvalancheAlarmActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_METRICS, metrics)
                putExtra(EXTRA_MESSAGE, message)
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
