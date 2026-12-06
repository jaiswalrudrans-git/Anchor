package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews
import io.anchor.app.R

class AddExpenseWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val quickAddPendingIntent = buildDeepLinkPendingIntent(context, "anchor://quickadd?type=expense")

        val fullView = RemoteViews(context.packageName, R.layout.widget_add_expense).apply {
            setOnClickPendingIntent(R.id.widget_root, quickAddPendingIntent)
            setOnClickPendingIntent(R.id.add_expense_btn, quickAddPendingIntent)
        }

        val smallView = RemoteViews(context.packageName, R.layout.widget_add_expense_small).apply {
            setOnClickPendingIntent(R.id.widget_root, quickAddPendingIntent)
            setOnClickPendingIntent(R.id.add_expense_btn, quickAddPendingIntent)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val viewMap = mapOf(
                SizeF(40f, 40f) to smallView,
                SizeF(110f, 40f) to fullView
            )
            appWidgetManager.updateAppWidget(appWidgetId, RemoteViews(viewMap))
        } else {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val view = if (minWidth < 90) smallView else fullView
            appWidgetManager.updateAppWidget(appWidgetId, view)
        }
    }
}
