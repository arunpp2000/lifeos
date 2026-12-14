package com.lifeos.lifeos

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent

/**
 * Watches foreground window transitions and immediately shows [BlockedAppActivity]
 * whenever a user opens an app outside its allowed schedule.
 */
class AppBlockerAccessibilityService : AccessibilityService() {

    private var lastBlockedPackage: String? = null
    private var lastBlockedAtMs: Long = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg.isBlank() || pkg == packageName || pkg == "com.android.systemui") return
        if (pkg == defaultLauncherPackage()) return

        val blockingRule = AppBlockRuleStore.findBlockingRule(this, pkg) ?: return

        val nowMs = SystemClock.elapsedRealtime()
        if (pkg == lastBlockedPackage && nowMs - lastBlockedAtMs < 700L) {
            return
        }
        lastBlockedPackage = pkg
        lastBlockedAtMs = nowMs

        val intent = Intent(this, BlockedAppActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(BlockedAppActivity.EXTRA_APP_NAME, blockingRule.appName)
            putExtra(BlockedAppActivity.EXTRA_PACKAGE_NAME, blockingRule.packageName)
            putExtra(
                BlockedAppActivity.EXTRA_SCHEDULE,
                AppBlockRuleStore.formatScheduleSummary(blockingRule)
            )
            putExtra(BlockedAppActivity.EXTRA_ALLOW_ONLY, blockingRule.allowOnlyInWindow)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {
        // No ongoing state to clean up.
    }

    private fun defaultLauncherPackage(): String? {
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.resolveActivity(
                homeIntent,
                PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
        }
        return info?.activityInfo?.packageName
    }
}
