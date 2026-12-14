package com.lifeos.lifeos

import android.content.Context
import org.json.JSONArray
import java.util.Calendar
import java.util.Locale

data class NativeAppBlockRule(
    val id: String,
    val packageName: String,
    val appName: String,
    val startMinutes: Int,
    val endMinutes: Int,
    val weekdays: Int,
    val allowOnlyInWindow: Boolean,
    val enabled: Boolean,
)

/**
 * Persists and evaluates App Blocker rules in SharedPreferences so
 * [AppBlockerAccessibilityService] can enforce schedules even when the Flutter
 * engine is not running.
 */
object AppBlockRuleStore {
    private const val PREFS_NAME = "lifeos_app_blocker"
    private const val KEY_RULES_JSON = "rules_json"

    fun saveRulesJson(context: Context, json: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_RULES_JSON, json)
            .apply()
    }

    fun loadRules(context: Context): List<NativeAppBlockRule> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_RULES_JSON, null) ?: return emptyList()
        return parseRules(raw)
    }

    fun parseRules(raw: String): List<NativeAppBlockRule> {
        val result = mutableListOf<NativeAppBlockRule>()
        val array = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return emptyList()
        }
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val pkg = obj.optString("packageName", "")
            if (pkg.isBlank()) continue
            result.add(
                NativeAppBlockRule(
                    id = obj.optString("id", pkg),
                    packageName = pkg,
                    appName = obj.optString("appName", pkg),
                    startMinutes = obj.optInt("startMinutes", 0).coerceIn(0, 1439),
                    endMinutes = obj.optInt("endMinutes", 0).coerceIn(0, 1439),
                    weekdays = obj.optInt("weekdays", 127),
                    allowOnlyInWindow = obj.optBoolean("allowOnlyInWindow", true),
                    enabled = obj.optBoolean("enabled", true),
                )
            )
        }
        return result
    }

    fun findBlockingRule(
        context: Context,
        packageName: String,
        calendar: Calendar = Calendar.getInstance(),
    ): NativeAppBlockRule? {
        val rules = loadRules(context)
        for (rule in rules) {
            if (rule.packageName == packageName && isBlockedNow(rule, calendar)) {
                return rule
            }
        }
        return null
    }

    fun isBlockedNow(rule: NativeAppBlockRule, calendar: Calendar = Calendar.getInstance()): Boolean {
        if (!rule.enabled) return false
        val active = isWindowActive(rule, calendar)
        return if (rule.allowOnlyInWindow) !active else active
    }

    fun isWindowActive(rule: NativeAppBlockRule, calendar: Calendar): Boolean {
        val nowMinutes = calendar.get(Calendar.HOUR_OF_DAY) * 60 + calendar.get(Calendar.MINUTE)
        // Calendar.DAY_OF_WEEK: Sun=1, Mon=2 .. Sat=7 -> convert to Mon=0 .. Sun=6
        val todayBit = (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7
        val yesterdayBit = (todayBit + 6) % 7

        val start = rule.startMinutes
        val end = rule.endMinutes
        return when {
            start == end -> isDayScheduled(rule.weekdays, todayBit)
            start < end -> isDayScheduled(rule.weekdays, todayBit) &&
                nowMinutes >= start && nowMinutes < end
            else -> (isDayScheduled(rule.weekdays, todayBit) && nowMinutes >= start) ||
                (isDayScheduled(rule.weekdays, yesterdayBit) && nowMinutes < end)
        }
    }

    private fun isDayScheduled(mask: Int, dayBit: Int): Boolean =
        (mask and (1 shl dayBit)) != 0

    fun formatScheduleSummary(rule: NativeAppBlockRule): String {
        val timeRange = "${formatMinutes(rule.startMinutes)} – ${formatMinutes(rule.endMinutes)}"
        val days = when (rule.weekdays) {
            127 -> "Every day"
            31 -> "Weekdays"
            96 -> "Weekends"
            else -> {
                val names = arrayOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
                (0..6).filter { isDayScheduled(rule.weekdays, it) }
                    .joinToString(", ") { names[it] }
                    .ifEmpty { "No days selected" }
            }
        }
        val prefix = if (rule.allowOnlyInWindow) "Allowed only" else "Blocked"
        return "$prefix $timeRange · $days"
    }

    private fun formatMinutes(totalMinutes: Int): String {
        val h24 = (totalMinutes / 60) % 24
        val m = totalMinutes % 60
        val amPm = if (h24 >= 12) "PM" else "AM"
        val h12 = when {
            h24 == 0 -> 12
            h24 > 12 -> h24 - 12
            else -> h24
        }
        return String.format(Locale.getDefault(), "%d:%02d %s", h12, m, amPm)
    }
}
