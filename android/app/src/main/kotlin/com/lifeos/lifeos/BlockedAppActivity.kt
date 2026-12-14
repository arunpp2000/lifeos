package com.lifeos.lifeos

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher

/**
 * Full-screen overlay activity displayed when a user tries to open an app
 * outside its allowed LifeOS App Blocker schedule.
 */
class BlockedAppActivity : Activity() {

    companion object {
        const val EXTRA_APP_NAME = "appName"
        const val EXTRA_PACKAGE_NAME = "packageName"
        const val EXTRA_SCHEDULE = "schedule"
        const val EXTRA_ALLOW_ONLY = "allowOnly"
    }

    private var backCallback: OnBackInvokedCallback? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val callback = OnBackInvokedCallback { goHomeAndFinish() }
            backCallback = callback
            onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT,
                callback
            )
        }

        renderContent(intent)
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        if (intent != null) {
            setIntent(intent)
            renderContent(intent)
        }
    }

    override fun onDestroy() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && backCallback != null) {
            onBackInvokedDispatcher.unregisterOnBackInvokedCallback(backCallback!!)
        }
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        goHomeAndFinish()
    }

    private fun renderContent(intent: Intent) {
        val appName = intent.getStringExtra(EXTRA_APP_NAME)?.takeIf { it.isNotBlank() } ?: "This app"
        val schedule = intent.getStringExtra(EXTRA_SCHEDULE).orEmpty()
        val allowOnly = intent.getBooleanExtra(EXTRA_ALLOW_ONLY, true)

        val bg = Color.parseColor("#0B0D13")
        val cardBg = Color.parseColor("#141722")
        val border = Color.parseColor("#242938")
        val accent = Color.parseColor("#EF4444")
        val primary = Color.parseColor("#6C63FF")
        val textPrimary = Color.parseColor("#F5F7FF")
        val textSecondary = Color.parseColor("#9AA3B8")

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(bg)
            setPadding(dp(24), dp(32), dp(24), dp(32))
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(28), dp(24), dp(24))
            background = GradientDrawable().apply {
                setColor(cardBg)
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), border)
            }
        }

        val badge = TextView(this).apply {
            text = "BLOCKED"
            setTextColor(accent)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.12f
            setPadding(dp(14), dp(6), dp(14), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#26EF4444"))
                cornerRadius = dp(100).toFloat()
            }
        }

        val title = TextView(this).apply {
            text = "$appName is locked"
            setTextColor(textPrimary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(20), 0, dp(8))
        }

        val message = TextView(this).apply {
            text = if (allowOnly) {
                "You can only open $appName during your scheduled window."
            } else {
                "$appName is blocked during this scheduled window."
            }
            setTextColor(textSecondary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(16))
        }

        val scheduleView = TextView(this).apply {
            text = schedule
            setTextColor(textPrimary)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(10), dp(14), dp(10))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#1B2030"))
                cornerRadius = dp(12).toFloat()
            }
            visibility = if (schedule.isBlank()) View.GONE else View.VISIBLE
        }

        val homeBtn = Button(this).apply {
            text = "Go to Home"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            isAllCaps = false
            setPadding(dp(24), dp(14), dp(24), dp(14))
            background = GradientDrawable().apply {
                setColor(primary)
                cornerRadius = dp(16).toFloat()
            }
            setOnClickListener { goHomeAndFinish() }
        }

        val btnParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            topMargin = dp(24)
        }

        card.addView(badge)
        card.addView(title)
        card.addView(message)
        card.addView(scheduleView)
        card.addView(homeBtn, btnParams)

        val cardParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        )
        root.addView(card, cardParams)
        setContentView(root)
    }

    private fun goHomeAndFinish() {
        val home = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(home)
        finish()
    }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()
}
