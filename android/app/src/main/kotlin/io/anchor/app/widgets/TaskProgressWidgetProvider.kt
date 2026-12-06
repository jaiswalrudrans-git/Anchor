package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.widget.RemoteViews
import io.anchor.app.R
import kotlin.math.max

open class TaskProgressWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_task_progress)

        // Apply background style if configured (defaults to solid)
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        val homePendingIntent = buildDeepLinkPendingIntent(context, "anchor://home")
        views.setOnClickPendingIntent(R.id.widget_root, homePendingIntent)

        val isNight = isNight(context)
        val accentColor = getAccentColor(context, snapshot.theme)
        val total = snapshot.tasksTotal
        val done = snapshot.tasksDone

        // Render circular progress ring bitmap
        val bitmap = renderProgressRing(total, done, accentColor, isNight)
        views.setImageViewBitmap(R.id.ring_image_view, bitmap)

        val caption = if (total > 0 && done == total) {
            "all done"
        } else if (total > 0) {
            "$done of $total done"
        } else {
            "no tasks"
        }
        views.setTextViewText(R.id.ring_caption, caption)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun renderProgressRing(
        total: Int,
        done: Int,
        accentColor: Int,
        isNight: Boolean
    ): Bitmap {
        val size = 260
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val cx = size / 2f
        val cy = size / 2f
        val strokeWidth = 24f
        val radius = (size / 2f) - strokeWidth

        val trackColor = Color.parseColor(if (isNight) "#26262B" else "#E4E4E7")
        val textColorPrimary = Color.parseColor(if (isNight) "#EDEDED" else "#111111")
        val textColorSecondary = Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")

        // 1. Draw track circle
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            this.strokeWidth = strokeWidth
            color = trackColor
        }
        canvas.drawCircle(cx, cy, radius, trackPaint)

        // 2. Draw progress arc
        if (total > 0 && done > 0) {
            val sweep = (done.toFloat() / max(1, total)) * 360f
            val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                this.strokeWidth = strokeWidth
                this.strokeCap = Paint.Cap.ROUND
                color = accentColor
            }
            val rect = RectF(cx - radius, cy - radius, cx + radius, cy + radius)
            canvas.drawArc(rect, -90f, sweep, false, arcPaint)
        }

        // 3. Draw Center Text
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER
            color = textColorPrimary
            textSize = 72f
            isFakeBoldText = true
        }

        if (total > 0 && done == total) {
            val checkPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = accentColor
                style = Paint.Style.STROKE
                this.strokeWidth = 14f
                this.strokeCap = Paint.Cap.ROUND
            }
            canvas.drawLine(cx - 36f, cy, cx - 10f, cy + 26f, checkPaint)
            canvas.drawLine(cx - 10f, cy + 26f, cx + 36f, cy - 26f, checkPaint)
        } else {
            val textY = cy - ((textPaint.descent() + textPaint.ascent()) / 2) - 8f
            canvas.drawText("$done", cx, textY, textPaint)

            val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textAlign = Paint.Align.CENTER
                color = textColorSecondary
                textSize = 28f
            }
            val subY = textY + 40f
            canvas.drawText("/ $total", cx, subY, subPaint)
        }

        return bitmap
    }
}
