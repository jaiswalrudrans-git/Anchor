package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import io.anchor.app.R

class UpcomingExamsWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_upcoming_exams)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        // Deep links
        val academicPendingIntent = buildDeepLinkPendingIntent(context, "anchor://academic")
        views.setOnClickPendingIntent(R.id.header_container, academicPendingIntent)
        views.setOnClickPendingIntent(R.id.exams_empty_view, academicPendingIntent)
        views.setOnClickPendingIntent(R.id.exams_signed_out_view, academicPendingIntent)

        // Config filters
        val subjectsFilter = WidgetConfigStore.getSubjectsFilter(context, appWidgetId)
        val maxRows = WidgetConfigStore.getMaxRows(context, appWidgetId, 3).coerceIn(1, 3)
        val textSize = WidgetConfigStore.getTextSize(context, appWidgetId)
        val titleSizeSp = if (textSize == "large") 14f else 13f

        var exams = snapshot.exams.filter { !it.isCompleted }
        if (subjectsFilter.isNotEmpty()) {
            exams = exams.filter { subjectsFilter.contains(it.subject) }
        }
        val displayedExams = exams.take(maxRows)

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.exams_signed_out_view, View.VISIBLE)
            views.setViewVisibility(R.id.exams_empty_view, View.GONE)
            views.setViewVisibility(R.id.exams_items_container, View.GONE)
        } else if (displayedExams.isEmpty()) {
            views.setViewVisibility(R.id.exams_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.exams_empty_view, View.VISIBLE)
            views.setViewVisibility(R.id.exams_items_container, View.GONE)
        } else {
            views.setViewVisibility(R.id.exams_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.exams_empty_view, View.GONE)
            views.setViewVisibility(R.id.exams_items_container, View.VISIBLE)
        }

        val rowIds = listOf(R.id.exam_row_1, R.id.exam_row_2, R.id.exam_row_3)
        val tagIds = listOf(R.id.exam_tag_1, R.id.exam_tag_2, R.id.exam_tag_3)
        val titleIds = listOf(R.id.exam_title_1, R.id.exam_title_2, R.id.exam_title_3)
        val dueIds = listOf(R.id.exam_due_1, R.id.exam_due_2, R.id.exam_due_3)

        for (i in 0 until 3) {
            if (i < displayedExams.size) {
                val exam = displayedExams[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setTextViewText(tagIds[i], exam.subject.uppercase())
                views.setTextViewText(titleIds[i], exam.title)
                views.setTextViewTextSize(titleIds[i], TypedValue.COMPLEX_UNIT_SP, titleSizeSp)

                val (dateLabel, _) = computeRelativeDate(exam.date)
                views.setTextViewText(dueIds[i], dateLabel)

                val rowIntent = buildDeepLinkPendingIntent(context, "anchor://academic?id=${exam.id}")
                views.setOnClickPendingIntent(rowIds[i], rowIntent)
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
