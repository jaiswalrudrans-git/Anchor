package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews
import io.anchor.app.R

class SpendingBarWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_spending_bar)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        val expensePendingIntent = buildDeepLinkPendingIntent(context, "anchor://expenses")
        views.setOnClickPendingIntent(R.id.widget_root, expensePendingIntent)

        val hideAmounts = WidgetConfigStore.getHideAmounts(context, appWidgetId)
        val expense = snapshot.expense

        if (!snapshot.signedIn) {
            views.setTextViewText(R.id.spending_bar_label, context.getString(R.string.widget_sign_in_required))
            views.setProgressBar(R.id.spending_bar_progress, 100, 0, false)
        } else if (!expense.hasAllowance) {
            views.setTextViewText(R.id.spending_bar_label, context.getString(R.string.widget_no_allowance))
            views.setProgressBar(R.id.spending_bar_progress, 100, 0, false)
        } else {
            val ratio = if (expense.allowance > 0) expense.spent / expense.allowance else 0.0
            val progressPercent = (ratio * 100).toInt().coerceIn(0, 100)
            views.setProgressBar(R.id.spending_bar_progress, 100, progressPercent, false)

            // Tone thresholds: danger >= 100%, warning >= 80%, accent otherwise
            val toneColor = when {
                ratio >= 1.0 -> Color.parseColor("#EF4444") // Danger
                ratio >= 0.8 -> Color.parseColor("#F59E0B") // Warning
                else -> getAccentColor(context, snapshot.theme)
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(
                    R.id.spending_bar_progress,
                    "setProgressTintList",
                    ColorStateList.valueOf(toneColor)
                )
            } else {
                views.setInt(R.id.spending_bar_progress, "setColorFilter", toneColor)
            }

            val label = if (hideAmounts) {
                "•••••• of ••••••"
            } else {
                "${expense.currencySymbol}${expense.spent.toInt()} of ${expense.currencySymbol}${expense.allowance.toInt()}"
            }
            views.setTextViewText(R.id.spending_bar_label, label)
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
