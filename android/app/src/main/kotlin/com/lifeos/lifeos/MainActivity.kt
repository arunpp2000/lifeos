package com.lifeos.lifeos

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.AppOpsManager
import android.app.NotificationManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.concurrent.Executors

/**
 * Hosts the Flutter UI and exposes native Android capabilities to Dart over
 * the `com.lifeos/native` MethodChannel:
 *
 *  - Digital wellbeing: today's per-app screen time via UsageStatsManager.
 *  - Focus mode: toggling Do Not Disturb via NotificationManager.
 *  - App blocker: listing installed apps, syncing rules, and AccessibilityService status.
 *
 * See `lib/core/services/native_bridge.dart` for the Dart side.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "com.lifeos/native"
    private val bgExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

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
                        "getInstalledApps" -> {
                            bgExecutor.execute {
                                try {
                                    val apps = loadInstalledApps()
                                    mainHandler.post { result.success(apps) }
                                } catch (e: Exception) {
                                    mainHandler.post { result.error("NATIVE_ERROR", e.message, null) }
                                }
                            }
                        }
                        "isAppBlockerServiceEnabled" -> result.success(isAppBlockerServiceEnabled())
                        "openAccessibilitySettings" -> {
                            openSettings(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            result.success(true)
                        }
                        "syncAppBlockRules" -> {
                            val rulesJson = call.argument<String>("rulesJson") ?: "[]"
                            AppBlockRuleStore.saveRulesJson(this, rulesJson)
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("NATIVE_ERROR", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        bgExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun notificationManager(): NotificationManager =
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun openSettings(action: String) {
        val intent = Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun isAppBlockerServiceEnabled(): Boolean {
        val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
        val enabledServices = am.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
        val expectedClass = AppBlockerAccessibilityService::class.java.name
        return enabledServices.any { info ->
            val si = info.resolveInfo?.serviceInfo
            si?.packageName == packageName && si.name == expectedClass
        }
    }

    private fun loadInstalledApps(): List<Map<String, Any>> {
        val pm = packageManager
        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(launcherIntent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(launcherIntent, 0)
        }

        val seen = HashSet<String>()
        val apps = mutableListOf<Map<String, Any>>()
        for (ri in resolveInfos) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm)?.toString()?.takeIf { it.isNotBlank() } ?: pkg
            val iconBytes = try {
                drawableToPngBytes(ri.loadIcon(pm))
            } catch (_: Exception) {
                ByteArray(0)
            }
            apps.add(
                mapOf(
                    "packageName" to pkg,
                    "appName" to label,
                    "iconBytes" to iconBytes,
                )
            )
        }
        apps.sortBy { (it["appName"] as String).lowercase() }
        return apps
    }

    private fun drawableToPngBytes(drawable: Drawable): ByteArray {
        val size = 72
        val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
            Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
        } else {
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            bmp
        }
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 90, stream)
        return stream.toByteArray()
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
