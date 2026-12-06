package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StrikethroughSpan
import android.util.TypedValue
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import es.antonborri.home_widget.HomeWidgetPlugin
import io.anchor.app.R

class TodayTasksWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        )
        return TodayTasksViewsFactory(applicationContext, appWidgetId)
    }
}

class TodayTasksViewsFactory(
    private val context: Context,
    private val appWidgetId: Int
) : RemoteViewsService.RemoteViewsFactory {

    private var tasks: List<TaskItem> = emptyList()
    private var isNight: Boolean = false
    private var isLargeText: Boolean = false

    override fun onCreate() {
        loadData()
    }

    override fun onDataSetChanged() {
        loadData()
    }

    private fun loadData() {
        val prefs = HomeWidgetPlugin.getData(context)
        val snapshot = AnchorWidgetBase.parseSnapshot(prefs)
        isNight = AnchorWidgetBase.isNight(context)

        val showCompleted = if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            WidgetConfigStore.getShowCompleted(context, appWidgetId)
        } else true

        val maxRows = if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            WidgetConfigStore.getMaxRows(context, appWidgetId, 5)
        } else 5

        val textSize = if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
            WidgetConfigStore.getTextSize(context, appWidgetId)
        } else "normal"
        isLargeText = (textSize == "large")

        var filtered = snapshot.tasksToday
        if (!showCompleted) {
            filtered = filtered.filter { !it.done }
        }
        tasks = filtered.take(maxRows)
    }

    override fun onDestroy() {
        tasks = emptyList()
    }

    override fun getCount(): Int = tasks.size

    override fun getViewAt(position: Int): RemoteViews {
        if (position !in tasks.indices) {
            return RemoteViews(context.packageName, R.layout.widget_task_item)
        }

        val task = tasks[position]
        val views = RemoteViews(context.packageName, R.layout.widget_task_item)

        if (isLargeText) {
            views.setTextViewTextSize(R.id.task_title, TypedValue.COMPLEX_UNIT_SP, 15f)
        } else {
            views.setTextViewTextSize(R.id.task_title, TypedValue.COMPLEX_UNIT_SP, 13f)
        }

        if (task.done) {
            val span = SpannableString(task.title)
            span.setSpan(StrikethroughSpan(), 0, span.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            views.setTextViewText(R.id.task_title, span)
            views.setTextColor(
                R.id.task_title,
                Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")
            )
            views.setImageViewResource(R.id.task_checkbox, R.drawable.widget_checkbox_checked)
        } else {
            views.setTextViewText(R.id.task_title, task.title)
            views.setTextColor(
                R.id.task_title,
                Color.parseColor(if (isNight) "#EDEDED" else "#111111")
            )
            views.setImageViewResource(R.id.task_checkbox, R.drawable.widget_checkbox_unchecked)
        }

        // Fill-in intent to toggle this specific task
        val fillInIntent = Intent().apply {
            data = Uri.parse("anchor://complete-task?id=${task.id}")
        }
        views.setOnClickFillInIntent(R.id.task_checkbox, fillInIntent)
        views.setOnClickFillInIntent(R.id.task_item_root, fillInIntent)

        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = true
}
