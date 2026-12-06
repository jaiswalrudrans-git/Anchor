package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import io.anchor.app.R

class AssignmentsDueWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_assignments_due)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        // Deep links
        val academicPendingIntent = buildDeepLinkPendingIntent(context, "anchor://academic")
        views.setOnClickPendingIntent(R.id.header_container, academicPendingIntent)
        views.setOnClickPendingIntent(R.id.assignments_empty_view, academicPendingIntent)
        views.setOnClickPendingIntent(R.id.assignments_signed_out_view, academicPendingIntent)

        // Config filters
        val subjectsFilter = WidgetConfigStore.getSubjectsFilter(context, appWidgetId)
        val maxRows = WidgetConfigStore.getMaxRows(context, appWidgetId, 3).coerceIn(1, 3)
        val textSize = WidgetConfigStore.getTextSize(context, appWidgetId)
        val titleSizeSp = if (textSize == "large") 14f else 13f

        var assignments = snapshot.assignments.filter { !it.isCompleted }
        if (subjectsFilter.isNotEmpty()) {
            assignments = assignments.filter { subjectsFilter.contains(it.subject) }
        }
        val displayedAssignments = assignments.take(maxRows)

        if (!snapshot.signedIn) {
            views.setViewVisibility(R.id.assignments_signed_out_view, View.VISIBLE)
            views.setViewVisibility(R.id.assignments_empty_view, View.GONE)
            views.setViewVisibility(R.id.assignments_items_container, View.GONE)
        } else if (displayedAssignments.isEmpty()) {
            views.setViewVisibility(R.id.assignments_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.assignments_empty_view, View.VISIBLE)
            views.setViewVisibility(R.id.assignments_items_container, View.GONE)
        } else {
            views.setViewVisibility(R.id.assignments_signed_out_view, View.GONE)
            views.setViewVisibility(R.id.assignments_empty_view, View.GONE)
            views.setViewVisibility(R.id.assignments_items_container, View.VISIBLE)
        }

        val rowIds = listOf(R.id.assign_row_1, R.id.assign_row_2, R.id.assign_row_3)
        val tagIds = listOf(R.id.assign_tag_1, R.id.assign_tag_2, R.id.assign_tag_3)
        val titleIds = listOf(R.id.assign_title_1, R.id.assign_title_2, R.id.assign_title_3)
        val dueIds = listOf(R.id.assign_due_1, R.id.assign_due_2, R.id.assign_due_3)

        val isNight = isNight(context)
        val normalDueColor = Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")
        val dangerDueColor = Color.parseColor("#EF4444") // Danger tone for overdue

        for (i in 0 until 3) {
            if (i < displayedAssignments.size) {
                val assign = displayedAssignments[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setTextViewText(tagIds[i], assign.subject.uppercase())
                views.setTextViewText(titleIds[i], assign.title)
                views.setTextViewTextSize(titleIds[i], TypedValue.COMPLEX_UNIT_SP, titleSizeSp)

                val (dateLabel, isOverdue) = computeRelativeDate(assign.date)
                views.setTextViewText(dueIds[i], dateLabel)
                views.setTextColor(dueIds[i], if (isOverdue) dangerDueColor else normalDueColor)

                val rowIntent = buildDeepLinkPendingIntent(context, "anchor://academic?id=${assign.id}")
                views.setOnClickPendingIntent(rowIds[i], rowIntent)
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
