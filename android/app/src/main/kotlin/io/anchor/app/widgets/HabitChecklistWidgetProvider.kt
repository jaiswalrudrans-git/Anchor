package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import io.anchor.app.R

class HabitChecklistWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_habit_checklist)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        val habitsPendingIntent = buildDeepLinkPendingIntent(context, "anchor://habits")
        views.setOnClickPendingIntent(R.id.header_container, habitsPendingIntent)
        views.setOnClickPendingIntent(R.id.habits_empty_view, habitsPendingIntent)
        views.setOnClickPendingIntent(R.id.habits_signed_out_view, habitsPendingIntent)

        val habitsFilter = WidgetConfigStore.getHabitsFilter(context, appWidgetId)
        val maxChips = WidgetConfigStore.getMaxChips(context, appWidgetId, 6).coerceIn(1, 6)

        var habits = snapshot.habits
        if (habitsFilter.isNotEmpty()) {
            habits = habits.filter { habitsFilter.contains(it.name) }
        }
        val displayedHabits = habits.take(maxChips)

        val doneCount = displayedHabits.count { it.doneToday }
        views.setTextViewText(R.id.habits_counter_chip, "$doneCount/${displayedHabits.size}")

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.habits_signed_out_view, View.VISIBLE)
            views.setViewVisibility(R.id.habits_empty_view, View.GONE)
            views.setViewVisibility(R.id.habits_chips_container, View.GONE)
        } else if (displayedHabits.isEmpty()) {
            views.setViewVisibility(R.id.habits_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.habits_empty_view, View.VISIBLE)
            views.setViewVisibility(R.id.habits_chips_container, View.GONE)
        } else {
            views.setViewVisibility(R.id.habits_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.habits_empty_view, View.GONE)
            views.setViewVisibility(R.id.habits_chips_container, View.VISIBLE)
        }

        val chipIds = listOf(
            R.id.habit_chip_1, R.id.habit_chip_2, R.id.habit_chip_3,
            R.id.habit_chip_4, R.id.habit_chip_5, R.id.habit_chip_6
        )
        val iconIds = listOf(
            R.id.habit_icon_1, R.id.habit_icon_2, R.id.habit_icon_3,
            R.id.habit_icon_4, R.id.habit_icon_5, R.id.habit_icon_6
        )
        val titleIds = listOf(
            R.id.habit_title_1, R.id.habit_title_2, R.id.habit_title_3,
            R.id.habit_title_4, R.id.habit_title_5, R.id.habit_title_6
        )

        val isNight = isNight(context)
        val textPrimaryColor = Color.parseColor(if (isNight) "#EDEDED" else "#111111")
        val onAccentColor = getOnAccentColor(context, snapshot.theme)

        for (i in 0 until 6) {
            if (i < displayedHabits.size) {
                val habit = displayedHabits[i]
                views.setViewVisibility(chipIds[i], View.VISIBLE)
                views.setTextViewText(titleIds[i], habit.name)

                if (habit.doneToday) {
                    views.setInt(chipIds[i], "setBackgroundResource", R.drawable.widget_chip_accent)
                    views.setImageViewResource(iconIds[i], R.drawable.ic_widget_check)
                    views.setInt(iconIds[i], "setColorFilter", onAccentColor)
                    views.setTextColor(titleIds[i], onAccentColor)
                } else {
                    views.setInt(chipIds[i], "setBackgroundResource", R.drawable.widget_chip_bg)
                    views.setImageViewResource(iconIds[i], R.drawable.ic_widget_repeat)
                    val iconMutedColor = Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")
                    views.setInt(iconIds[i], "setColorFilter", iconMutedColor)
                    views.setTextColor(titleIds[i], textPrimaryColor)
                }

                // Tapping a chip toggles completion from widget!
                val toggleIntent = buildBackgroundPendingIntent(context, "anchor://complete-habit?id=${habit.id}")
                views.setOnClickPendingIntent(chipIds[i], toggleIntent)
            } else {
                views.setViewVisibility(chipIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
