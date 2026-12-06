package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import io.anchor.app.R

class AddAcademicWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_add_academic)
        val quickAddPendingIntent = buildDeepLinkPendingIntent(context, "anchor://quickadd?type=assignment")

        views.setOnClickPendingIntent(R.id.widget_root, quickAddPendingIntent)
        views.setOnClickPendingIntent(R.id.add_academic_btn, quickAddPendingIntent)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
