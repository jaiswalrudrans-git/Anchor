package io.anchor.app.widgets

import android.content.Context
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * Stores and manages per-appWidgetId configuration preferences.
 */
object WidgetConfigStore {

    private fun getPrefs(context: Context): SharedPreferences {
        return HomeWidgetPlugin.getData(context)
    }

    // 1. Show completed tasks (Today's tasks)
    fun getShowCompleted(context: Context, appWidgetId: Int): Boolean {
        return getPrefs(context).getBoolean("${appWidgetId}_show_completed", true)
    }

    fun setShowCompleted(context: Context, appWidgetId: Int, value: Boolean) {
        getPrefs(context).edit().putBoolean("${appWidgetId}_show_completed", value).apply()
    }

    // 2. Max rows / items (Today's tasks, Exams, Assignments)
    fun getMaxRows(context: Context, appWidgetId: Int, defaultVal: Int = 5): Int {
        return getPrefs(context).getInt("${appWidgetId}_max_rows", defaultVal)
    }

    fun setMaxRows(context: Context, appWidgetId: Int, value: Int) {
        getPrefs(context).edit().putInt("${appWidgetId}_max_rows", value).apply()
    }

    // 3. Subject filter (Exams & Assignments)
    fun getSubjectsFilter(context: Context, appWidgetId: Int): Set<String> {
        return getPrefs(context).getStringSet("${appWidgetId}_subjects", emptySet()) ?: emptySet()
    }

    fun setSubjectsFilter(context: Context, appWidgetId: Int, subjects: Set<String>) {
        getPrefs(context).edit().putStringSet("${appWidgetId}_subjects", subjects).apply()
    }

    // 4. Habits filter & max chips (Habits checklist)
    fun getHabitsFilter(context: Context, appWidgetId: Int): Set<String> {
        return getPrefs(context).getStringSet("${appWidgetId}_habits", emptySet()) ?: emptySet()
    }

    fun setHabitsFilter(context: Context, appWidgetId: Int, habits: Set<String>) {
        getPrefs(context).edit().putStringSet("${appWidgetId}_habits", habits).apply()
    }

    fun getMaxChips(context: Context, appWidgetId: Int, defaultVal: Int = 6): Int {
        return getPrefs(context).getInt("${appWidgetId}_max_chips", defaultVal)
    }

    fun setMaxChips(context: Context, appWidgetId: Int, value: Int) {
        getPrefs(context).edit().putInt("${appWidgetId}_max_chips", value).apply()
    }

    // 5. Privacy: Hide amounts on home screen (Balance & Spending bar)
    fun getHideAmounts(context: Context, appWidgetId: Int): Boolean {
        return getPrefs(context).getBoolean("${appWidgetId}_hide_amounts", false)
    }

    fun setHideAmounts(context: Context, appWidgetId: Int, value: Boolean) {
        getPrefs(context).edit().putBoolean("${appWidgetId}_hide_amounts", value).apply()
    }

    // 6. Background style: "solid", "soft", "transparent"
    fun getBackgroundStyle(context: Context, appWidgetId: Int): String {
        return getPrefs(context).getString("${appWidgetId}_bg_style", "solid") ?: "solid"
    }

    fun setBackgroundStyle(context: Context, appWidgetId: Int, style: String) {
        getPrefs(context).edit().putString("${appWidgetId}_bg_style", style).apply()
    }

    // 7. Text size: "normal", "large"
    fun getTextSize(context: Context, appWidgetId: Int): String {
        return getPrefs(context).getString("${appWidgetId}_text_size", "normal") ?: "normal"
    }

    fun setTextSize(context: Context, appWidgetId: Int, size: String) {
        getPrefs(context).edit().putString("${appWidgetId}_text_size", size).apply()
    }

    // Clean up stored preferences for a deleted widget instance
    fun clearConfig(context: Context, appWidgetId: Int) {
        clearConfig(getPrefs(context), appWidgetId)
    }

    fun clearConfig(prefs: SharedPreferences, appWidgetId: Int) {
        val prefix = "${appWidgetId}_"
        val editor = prefs.edit()
        val keysToRemove = prefs.all.keys.filter { it.startsWith(prefix) }
        for (key in keysToRemove) {
            editor.remove(key)
        }
        editor.apply()
    }
}
