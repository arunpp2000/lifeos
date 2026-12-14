package com.lifeos.lifeos

import android.app.AppOpsManager
import android.app.NotificationManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

/**
 * Hosts the Flutter UI and exposes native Android capabilities to Dart over
 * the `com.lifeos/native` MethodChannel:
 *
 *  - Digital wellbeing: today's per-app screen time via UsageStatsManager.
 *  - Focus mode: toggling Do Not Disturb via NotificationManager.
 *
 * See `lib/core/services/native_bridge.dart` for the Dart side.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "com.lifeos/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "hasUsageAccess" -> result.success(hasUsageAccess())
                        "openUsageAccessSettings" -> {
                            openSettings(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                            result.success(true)
                        }
                        "getTodayUsage" -> result.success(todayUsage())
                        "hasDndAccess" -> result.success(notificationManager().isNotificationPolicyAccessGranted)
                        "openDndSettings" -> {
                            openSettings(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                            result.success(true)
                        }
                        "setDnd" -> {
                            val enabled = call.argument<Boolean>("enabled") ?: false
                            result.success(setDnd(enabled))
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("NATIVE_ERROR", e.message, null)
                }
            }
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun openSettings(action: String) {
        val intent = Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun hasUsageAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun todayUsage(): Map<String, Any> {
        if (!hasUsageAccess()) {
            return mapOf("granted" to false, "totalMinutes" to 0, "apps" to emptyList<Map<String, Any>>())
        }
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val start = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val end = System.currentTimeMillis()

        val pm = packageManager
        val apps = usm.queryAndAggregateUsageStats(start, end).values
            .asSequence()
            .filter { it.totalTimeInForeground >= 60_000L && it.packageName != packageName }
            // Only count apps a user can launch (skips launchers and system services).
            .filter { pm.getLaunchIntentForPackage(it.packageName) != null }
            .sortedByDescending { it.totalTimeInForeground }
            .map { stat ->
                mapOf<String, Any>(
                    "packageName" to stat.packageName,
                    "appName" to labelFor(pm, stat.packageName),
                    "minutes" to (stat.totalTimeInForeground / 60_000L).toInt(),
                )
            }
            .toList()

        val total = apps.sumOf { it["minutes"] as Int }
        return mapOf("granted" to true, "totalMinutes" to total, "apps" to apps.take(10))
    }

    private fun labelFor(pm: PackageManager, pkg: String): String = try {
        @Suppress("DEPRECATION")
        val info = pm.getApplicationInfo(pkg, 0)
        pm.getApplicationLabel(info).toString()
    } catch (e: PackageManager.NameNotFoundException) {
        pkg
    }

    private fun setDnd(enabled: Boolean): Boolean {
        val nm = notificationManager()
        if (!nm.isNotificationPolicyAccessGranted) return false
        nm.setInterruptionFilter(
            if (enabled) NotificationManager.INTERRUPTION_FILTER_PRIORITY
            else NotificationManager.INTERRUPTION_FILTER_ALL
        )
        return true
    }
}
