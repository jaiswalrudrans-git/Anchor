package io.anchor.app.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import io.anchor.app.MainActivity
import io.anchor.app.R
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * Parsed data models for native Anchor widgets.
 */
data class TaskItem(val id: String, val title: String, val done: Boolean)
data class AcademicItem(val id: String, val title: String, val subject: String, val date: String, val itemType: String, val isCompleted: Boolean)
data class ExpenseData(val allowance: Double, val spent: Double, val remaining: Double, val currencySymbol: String, val hasAllowance: Boolean)
data class HabitItem(
    val id: String,
    val name: String,
    val iconKey: String,
    val doneToday: Boolean,
    val streak: Int,
    val past7Days: List<Boolean> = emptyList()
)
data class ThemeData(
    val accentLight: String,
    val accentDark: String,
    val onAccentLight: String,
    val onAccentDark: String,
    val accentSoftLight: String,
    val accentSoftDark: String
)

data class AnchorSnapshot(
    val schema: Int,
    val signedIn: Boolean,
    val updatedAt: String,
    val tasksToday: List<TaskItem>,
    val tasksTotal: Int,
    val tasksDone: Int,
    val killIdleUnlocked: Boolean,
    val killIdleRemaining: Int,
    val exams: List<AcademicItem>,
    val assignments: List<AcademicItem>,
    val expense: ExpenseData,
    val habits: List<HabitItem>,
    val theme: ThemeData
)

/**
 * Shared base class for all Anchor AppWidgetProviders.
 */
abstract class AnchorWidgetBase : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val snapshot = parseSnapshot(widgetData)
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId, snapshot)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) {
            WidgetConfigStore.clearConfig(context, id)
        }
    }

    abstract fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    )

    companion object {
        const val PREF_KEY_WIDGET_DATA = "anchor_widget_data"

        fun parseSnapshot(widgetData: SharedPreferences): AnchorSnapshot {
            val raw = widgetData.getString(PREF_KEY_WIDGET_DATA, null) ?: return defaultSignedOutSnapshot()
            return parseSnapshotJson(raw)
        }

        fun parseSnapshotJson(jsonStr: String): AnchorSnapshot {
            return try {
                val obj = JSONObject(jsonStr)
                val schema = obj.optInt("schema", 1)
                val signedIn = obj.optBoolean("signed_in", false)
                val updatedAt = obj.optString("updated_at", "")

                // Tasks
                val tasksList = mutableListOf<TaskItem>()
                val tasksArr = obj.optJSONArray("tasks_today") ?: JSONArray()
                for (i in 0 until tasksArr.length()) {
                    val t = tasksArr.optJSONObject(i) ?: continue
                    tasksList.add(
                        TaskItem(
                            id = t.optString("id", ""),
                            title = t.optString("title", "Task"),
                            done = t.optBoolean("done", false)
                        )
                    )
                }

                val tasksTotal = obj.optInt("tasks_total", tasksList.size)
                val tasksDone = obj.optInt("tasks_done", tasksList.count { it.done })
                val killIdleUnlocked = obj.optBoolean("kill_idle_unlocked", false)
                val killIdleRemaining = obj.optInt("kill_idle_remaining", tasksTotal - tasksDone)

                // Exams
                val examsList = mutableListOf<AcademicItem>()
                val examsArr = obj.optJSONArray("exams") ?: JSONArray()
                for (i in 0 until examsArr.length()) {
                    val e = examsArr.optJSONObject(i) ?: continue
                    examsList.add(
                        AcademicItem(
                            id = e.optString("id", ""),
                            title = e.optString("title", "Exam"),
                            subject = e.optString("subject", "Academics"),
                            date = e.optString("date", ""),
                            itemType = "exam",
                            isCompleted = e.optBoolean("is_completed", false)
                        )
                    )
                }

                // Assignments
                val assignmentsList = mutableListOf<AcademicItem>()
                val assignArr = obj.optJSONArray("assignments") ?: JSONArray()
                for (i in 0 until assignArr.length()) {
                    val a = assignArr.optJSONObject(i) ?: continue
                    assignmentsList.add(
                        AcademicItem(
                            id = a.optString("id", ""),
                            title = a.optString("title", "Assignment"),
                            subject = a.optString("subject", "Academics"),
                            date = a.optString("date", ""),
                            itemType = "assignment",
                            isCompleted = a.optBoolean("is_completed", false)
                        )
                    )
                }

                // Expenses
                val expObj = obj.optJSONObject("expense") ?: JSONObject()
                val expense = ExpenseData(
                    allowance = expObj.optDouble("allowance", 0.0),
                    spent = expObj.optDouble("spent", 0.0),
                    remaining = expObj.optDouble("remaining", 0.0),
                    currencySymbol = expObj.optString("currency_symbol", "₹"),
                    hasAllowance = expObj.optBoolean("has_allowance", false)
                )

                // Habits
                val habitsList = mutableListOf<HabitItem>()
                val habitsArr = obj.optJSONArray("habits") ?: JSONArray()
                for (i in 0 until habitsArr.length()) {
                    val h = habitsArr.optJSONObject(i) ?: continue
                    val pastDaysList = mutableListOf<Boolean>()
                    val pastArr = h.optJSONArray("past_7_days")
                    if (pastArr != null) {
                        for (d in 0 until pastArr.length()) {
                            pastDaysList.add(pastArr.optBoolean(d, false))
                        }
                    }
                    habitsList.add(
                        HabitItem(
                            id = h.optString("id", ""),
                            name = h.optString("name", "Habit"),
                            iconKey = h.optString("icon_key", "check_circle"),
                            doneToday = h.optBoolean("done_today", false),
                            streak = h.optInt("streak", 0),
                            past7Days = pastDaysList
                        )
                    )
                }

                // Theme
                val thObj = obj.optJSONObject("theme") ?: JSONObject()
                val theme = ThemeData(
                    accentLight = thObj.optString("accent_light", "#7556E8"),
                    accentDark = thObj.optString("accent_dark", "#A68BFF"),
                    onAccentLight = thObj.optString("on_accent_light", "#FFFFFF"),
                    onAccentDark = thObj.optString("on_accent_dark", "#111111"),
                    accentSoftLight = thObj.optString("accent_soft_light", "#ECE7FC"),
                    accentSoftDark = thObj.optString("accent_soft_dark", "#2B2245")
                )

                AnchorSnapshot(
                    schema = schema,
                    signedIn = signedIn,
                    updatedAt = updatedAt,
                    tasksToday = tasksList,
                    tasksTotal = tasksTotal,
                    tasksDone = tasksDone,
                    killIdleUnlocked = killIdleUnlocked,
                    killIdleRemaining = killIdleRemaining,
                    exams = examsList,
                    assignments = assignmentsList,
                    expense = expense,
                    habits = habitsList,
                    theme = theme
                )
            } catch (e: Exception) {
                defaultSignedOutSnapshot()
            }
        }

        fun defaultSignedOutSnapshot(): AnchorSnapshot {
            return AnchorSnapshot(
                schema = 1,
                signedIn = false,
                updatedAt = "",
                tasksToday = emptyList(),
                tasksTotal = 0,
                tasksDone = 0,
                killIdleUnlocked = false,
                killIdleRemaining = 0,
                exams = emptyList(),
                assignments = emptyList(),
                expense = ExpenseData(0.0, 0.0, 0.0, "₹", false),
                habits = emptyList(),
                theme = ThemeData(
                    accentLight = "#7556E8",
                    accentDark = "#A68BFF",
                    onAccentLight = "#FFFFFF",
                    onAccentDark = "#111111",
                    accentSoftLight = "#ECE7FC",
                    accentSoftDark = "#2B2245"
                )
            )
        }

        fun isNight(context: Context): Boolean {
            val nightMask = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            return nightMask == Configuration.UI_MODE_NIGHT_YES
        }

        fun getAccentColor(context: Context, theme: ThemeData): Int {
            return try {
                Color.parseColor(if (isNight(context)) theme.accentDark else theme.accentLight)
            } catch (_: Exception) {
                Color.parseColor("#7556E8")
            }
        }

        fun getOnAccentColor(context: Context, theme: ThemeData): Int {
            return try {
                Color.parseColor(if (isNight(context)) theme.onAccentDark else theme.onAccentLight)
            } catch (_: Exception) {
                Color.WHITE
            }
        }

        fun getAccentSoftColor(context: Context, theme: ThemeData): Int {
            return try {
                Color.parseColor(if (isNight(context)) theme.accentSoftDark else theme.accentSoftLight)
            } catch (_: Exception) {
                Color.parseColor("#ECE7FC")
            }
        }

        fun buildDeepLinkPendingIntent(context: Context, uriString: String): PendingIntent {
            val uri = Uri.parse(uriString)
            return HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri)
        }

        fun buildBackgroundPendingIntent(context: Context, uriString: String): PendingIntent {
            val uri = Uri.parse(uriString)
            return HomeWidgetBackgroundIntent.getBroadcast(context, uri)
        }

        /**
         * Calculates relative date label ("Today", "Tomorrow", "in 3 days", "Overdue (2d ago)").
         */
        fun computeRelativeDate(dateStr: String): Pair<String, Boolean> {
            if (dateStr.isEmpty()) return Pair("", false)
            return try {
                val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault())
                val itemDate = sdf.parse(dateStr) ?: return Pair(dateStr, false)

                val todayCal = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }

                val itemCal = Calendar.getInstance().apply {
                    time = itemDate
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }

                val diffMs = itemCal.timeInMillis - todayCal.timeInMillis
                val diffDays = TimeUnit.MILLISECONDS.toDays(diffMs).toInt()

                when {
                    diffDays == 0 -> Pair("Today", false)
                    diffDays == 1 -> Pair("Tomorrow", false)
                    diffDays > 1 -> Pair("in $diffDays days", false)
                    diffDays == -1 -> Pair("Yesterday", true)
                    else -> Pair("Overdue (${-diffDays}d ago)", true)
                }
            } catch (_: Exception) {
                Pair(dateStr, false)
            }
        }

        fun getBackgroundDrawable(style: String): Int {
            return when (style) {
                "soft" -> R.drawable.widget_bg_soft
                "transparent" -> R.drawable.widget_bg_transparent
                else -> R.drawable.widget_bg
            }
        }

        fun maskAmount(symbol: String): String = "$symbol ••••••"

        fun formatAmount(amount: Double, symbol: String): String {
            return String.format(Locale.getDefault(), "%s%,.2f", symbol, amount)
        }
    }
}
