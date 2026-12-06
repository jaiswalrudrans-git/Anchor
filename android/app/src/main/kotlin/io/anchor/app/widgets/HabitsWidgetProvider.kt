package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import io.anchor.app.R

class HabitsWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_habits)

        val habitsPendingIntent = buildDeepLinkPendingIntent(context, "anchor://habits")
        views.setOnClickPendingIntent(R.id.header_container, habitsPendingIntent)
        views.setOnClickPendingIntent(R.id.habits_empty_view, habitsPendingIntent)
        views.setOnClickPendingIntent(R.id.habits_signed_out_view, habitsPendingIntent)

        val isNight = isNight(context)
        val accentColor = getAccentColor(context, snapshot.theme)
        val onAccentColor = getOnAccentColor(context, snapshot.theme)
        val primaryTextColor = Color.parseColor(if (isNight) "#EDEDED" else "#111111")

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.habits_chips_row, View.GONE)
            views.setViewVisibility(R.id.habits_empty_view, View.GONE)
            views.setViewVisibility(R.id.habits_signed_out_view, View.VISIBLE)
            appWidgetManager.updateAppWidget(appWidgetId, views)
            return
        }

        val habits = snapshot.habits
        if (habits.isEmpty()) {
            views.setViewVisibility(R.id.habits_chips_row, View.GONE)
            views.setViewVisibility(R.id.habits_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.habits_empty_view, View.VISIBLE)
            appWidgetManager.updateAppWidget(appWidgetId, views)
            return
        }

        views.setViewVisibility(R.id.habits_signed_out_view, View.GONE)
        views.setViewVisibility(R.id.habits_empty_view, View.GONE)
        views.setViewVisibility(R.id.habits_chips_row, View.VISIBLE)

        val doneCount = habits.count { it.doneToday }
        views.setTextViewText(R.id.habits_streak_chip, "$doneCount/${habits.size}")

        val chipIds = listOf(
            R.id.habit_chip_1, R.id.habit_chip_2, R.id.habit_chip_3,
            R.id.habit_chip_4, R.id.habit_chip_5, R.id.habit_chip_6
        )
        val iconIds = listOf(
            R.id.habit_icon_1, R.id.habit_icon_2, R.id.habit_icon_3,
            R.id.habit_icon_4, R.id.habit_icon_5, R.id.habit_icon_6
        )

        for (i in 0 until 6) {
            if (i < habits.size) {
                val habit = habits[i]
                views.setViewVisibility(chipIds[i], View.VISIBLE)

                if (habit.doneToday) {
                    views.setImageViewResource(iconIds[i], R.drawable.ic_widget_check)
                    views.setInt(iconIds[i], "setBackgroundColor", accentColor)
                    views.setInt(iconIds[i], "setColorFilter", onAccentColor)
                } else {
                    val iconRes = resolveHabitIcon(habit.iconKey)
                    val cardBg = Color.parseColor(if (isNight) "#17171A" else "#F4F4F5")
                    views.setImageViewResource(iconIds[i], iconRes)
                    views.setInt(iconIds[i], "setBackgroundColor", cardBg)
                    views.setInt(iconIds[i], "setColorFilter", primaryTextColor)
                }

                // Interactive check-off intent
                val toggleIntent = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("anchor://complete-habit?id=${habit.id}")
                )
                views.setOnClickPendingIntent(chipIds[i], toggleIntent)
                views.setOnClickPendingIntent(iconIds[i], toggleIntent)
            } else {
                views.setViewVisibility(chipIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun resolveHabitIcon(iconKey: String): Int {
        return when (iconKey.lowercase()) {
            "fitness", "workout", "gym" -> R.drawable.ic_widget_add // or repeat
            "school", "study", "read" -> R.drawable.ic_widget_school
            "repeat" -> R.drawable.ic_widget_repeat
            else -> R.drawable.ic_widget_repeat
        }
    }
}
