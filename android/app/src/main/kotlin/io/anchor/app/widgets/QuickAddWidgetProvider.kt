package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews
import io.anchor.app.R

class QuickAddWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val accentColor = getAccentColor(context, snapshot.theme)
        val onAccentColor = getOnAccentColor(context, snapshot.theme)

        val fullView = buildFullView(context, accentColor, onAccentColor)
        val smallView = buildSmallView(context, accentColor, onAccentColor)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val viewMap = mapOf(
                SizeF(110f, 40f) to smallView,
                SizeF(250f, 40f) to fullView
            )
            appWidgetManager.updateAppWidget(appWidgetId, RemoteViews(viewMap))
        } else {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val view = if (minWidth < 200) smallView else fullView
            appWidgetManager.updateAppWidget(appWidgetId, view)
        }
    }

    private fun buildFullView(context: Context, accentColor: Int, onAccentColor: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_add)

        views.setInt(R.id.quick_add_main_btn, "setBackgroundColor", accentColor)
        views.setTextColor(R.id.quick_add_main_text, onAccentColor)
        views.setInt(R.id.quick_add_main_icon, "setColorFilter", onAccentColor)

        views.setOnClickPendingIntent(
            R.id.quick_add_main_btn,
            buildDeepLinkPendingIntent(context, "anchor://quickadd")
        )
        views.setOnClickPendingIntent(
            R.id.shortcut_task,
            buildDeepLinkPendingIntent(context, "anchor://quickadd?type=task")
        )
        views.setOnClickPendingIntent(
            R.id.shortcut_assignment,
            buildDeepLinkPendingIntent(context, "anchor://quickadd?type=assignment")
        )
        views.setOnClickPendingIntent(
            R.id.shortcut_exam,
            buildDeepLinkPendingIntent(context, "anchor://quickadd?type=exam")
        )
        views.setOnClickPendingIntent(
            R.id.shortcut_expense,
            buildDeepLinkPendingIntent(context, "anchor://quickadd?type=expense")
        )

        return views
    }

    private fun buildSmallView(context: Context, accentColor: Int, onAccentColor: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_add_small)

        views.setInt(R.id.quick_add_main_btn, "setBackgroundColor", accentColor)
        views.setTextColor(R.id.quick_add_main_text, onAccentColor)
        views.setInt(R.id.quick_add_main_icon, "setColorFilter", onAccentColor)

        views.setOnClickPendingIntent(
            R.id.quick_add_main_btn,
            buildDeepLinkPendingIntent(context, "anchor://quickadd")
        )
        views.setOnClickPendingIntent(
            R.id.widget_root,
            buildDeepLinkPendingIntent(context, "anchor://quickadd")
        )

        return views
    }
}
