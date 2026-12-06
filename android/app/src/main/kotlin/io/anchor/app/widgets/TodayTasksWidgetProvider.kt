package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import io.anchor.app.R

class TodayTasksWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_today_tasks)

        // Apply configured background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        // Header deep link -> Home
        val homePendingIntent = buildDeepLinkPendingIntent(context, "anchor://home")
        views.setOnClickPendingIntent(R.id.header_container, homePendingIntent)
        views.setOnClickPendingIntent(R.id.tasks_empty_view, homePendingIntent)
        views.setOnClickPendingIntent(R.id.tasks_signed_out_view, homePendingIntent)

        // Header is just title and a 3/5 count
        views.setTextViewText(
            R.id.tasks_counter_chip,
            "${snapshot.tasksDone}/${snapshot.tasksTotal}"
        )

        // Text size
        val textSize = WidgetConfigStore.getTextSize(context, appWidgetId)
        if (textSize == "large") {
            views.setTextViewTextSize(R.id.widget_title, TypedValue.COMPLEX_UNIT_SP, 16f)
        } else {
            views.setTextViewTextSize(R.id.widget_title, TypedValue.COMPLEX_UNIT_SP, 14f)
        }

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.tasks_signed_out_view, View.VISIBLE)
            views.setViewVisibility(R.id.tasks_empty_view, View.GONE)
            views.setViewVisibility(R.id.tasks_list, View.GONE)
        } else if (snapshot.tasksTotal == 0) {
            views.setViewVisibility(R.id.tasks_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.tasks_empty_view, View.VISIBLE)
            views.setTextViewText(R.id.tasks_empty_view, context.getString(R.string.widget_no_tasks))
            views.setViewVisibility(R.id.tasks_list, View.GONE)
        } else if (snapshot.tasksTotal > 0 && snapshot.tasksDone == snapshot.tasksTotal) {
            views.setViewVisibility(R.id.tasks_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.tasks_empty_view, View.VISIBLE)
            views.setTextViewText(R.id.tasks_empty_view, context.getString(R.string.widget_all_done))
            views.setViewVisibility(R.id.tasks_list, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.tasks_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.tasks_empty_view, View.GONE)
            views.setViewVisibility(R.id.tasks_list, View.VISIBLE)
        }

        // Set remote adapter for tasks list
        val serviceIntent = Intent(context, TodayTasksWidgetService::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
        }
        views.setRemoteAdapter(R.id.tasks_list, serviceIntent)

        // PendingIntent template for item checkbox clicks
        val templateIntent = HomeWidgetBackgroundIntent.getBroadcast(
            context,
            Uri.parse("anchor://complete-task")
        )
        views.setPendingIntentTemplate(R.id.tasks_list, templateIntent)

        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.tasks_list)
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
