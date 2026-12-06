package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import io.anchor.app.R

class AcademicRadarWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_academic_radar)

        val academicsPendingIntent = buildDeepLinkPendingIntent(context, "anchor://academics")
        views.setOnClickPendingIntent(R.id.widget_root, academicsPendingIntent)

        val isNight = isNight(context)
        val dangerColor = Color.parseColor(if (isNight) "#FFFF7A7A" else "#D64545")
        val secondaryTextColor = Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.academic_items_container, View.GONE)
            views.setViewVisibility(R.id.academic_empty_view, View.GONE)
            views.setViewVisibility(R.id.academic_signed_out_view, View.VISIBLE)
            appWidgetManager.updateAppWidget(appWidgetId, views)
            return
        }

        // Combine exams and assignments
        val allItems = (snapshot.exams + snapshot.assignments).sortedBy { it.date }

        if (allItems.isEmpty()) {
            views.setViewVisibility(R.id.academic_items_container, View.GONE)
            views.setViewVisibility(R.id.academic_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.academic_empty_view, View.VISIBLE)
            appWidgetManager.updateAppWidget(appWidgetId, views)
            return
        }

        views.setViewVisibility(R.id.academic_signed_out_view, View.GONE)
        views.setViewVisibility(R.id.academic_empty_view, View.GONE)
        views.setViewVisibility(R.id.academic_items_container, View.VISIBLE)

        val rowIds = listOf(R.id.academic_row_1, R.id.academic_row_2, R.id.academic_row_3)
        val tagIds = listOf(R.id.academic_tag_1, R.id.academic_tag_2, R.id.academic_tag_3)
        val titleIds = listOf(R.id.academic_title_1, R.id.academic_title_2, R.id.academic_title_3)
        val dueIds = listOf(R.id.academic_due_1, R.id.academic_due_2, R.id.academic_due_3)

        for (i in 0 until 3) {
            if (i < allItems.size) {
                val item = allItems[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setTextViewText(tagIds[i], item.subject.take(8).uppercase())
                views.setTextViewText(titleIds[i], item.title)

                val (relativeDate, isOverdue) = computeRelativeDate(item.date)
                views.setTextViewText(dueIds[i], relativeDate)
                views.setTextColor(dueIds[i], if (isOverdue) dangerColor else secondaryTextColor)
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
