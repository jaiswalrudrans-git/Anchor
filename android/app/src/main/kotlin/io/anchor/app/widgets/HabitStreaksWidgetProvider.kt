package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import io.anchor.app.R

class HabitStreaksWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_habit_streaks)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        val habitsPendingIntent = buildDeepLinkPendingIntent(context, "anchor://habits")
        views.setOnClickPendingIntent(R.id.widget_root, habitsPendingIntent)

        val topHabit = snapshot.habits.maxByOrNull { it.streak }

        if (!snapshot.signedIn) {
            views.setTextViewText(R.id.streaks_empty_view, context.getString(R.string.widget_sign_in_required))
            views.setViewVisibility(R.id.streaks_empty_view, View.VISIBLE)
            views.setViewVisibility(R.id.streak_habit_title, View.GONE)
            views.setViewVisibility(R.id.streak_days_row, View.GONE)
            views.setTextViewText(R.id.streak_count_text, "0")
        } else if (topHabit == null) {
            views.setTextViewText(R.id.streaks_empty_view, context.getString(R.string.widget_no_habits))
            views.setViewVisibility(R.id.streaks_empty_view, View.VISIBLE)
            views.setViewVisibility(R.id.streak_habit_title, View.GONE)
            views.setViewVisibility(R.id.streak_days_row, View.GONE)
            views.setTextViewText(R.id.streak_count_text, "0")
        } else {
            views.setViewVisibility(R.id.streaks_empty_view, View.GONE)
            views.setViewVisibility(R.id.streak_habit_title, View.VISIBLE)
            views.setViewVisibility(R.id.streak_days_row, View.VISIBLE)

            views.setTextViewText(R.id.streak_habit_title, topHabit.name)
            views.setTextViewText(R.id.streak_count_text, "${topHabit.streak}")

            val dotIds = listOf(
                R.id.streak_dot_1, R.id.streak_dot_2, R.id.streak_dot_3,
                R.id.streak_dot_4, R.id.streak_dot_5, R.id.streak_dot_6,
                R.id.streak_dot_7
            )
            val past7Days = topHabit.past7Days
            for (i in 0 until 7) {
                val isDone = if (i < past7Days.size) past7Days[i] else false
                views.setImageViewResource(
                    dotIds[i],
                    if (isDone) R.drawable.widget_circle_accent else R.drawable.widget_circle_card
                )
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
