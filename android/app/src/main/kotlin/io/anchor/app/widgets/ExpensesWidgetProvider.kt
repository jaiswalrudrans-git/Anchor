package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews
import io.anchor.app.R

class ExpensesWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val accentColor = getAccentColor(context, snapshot.theme)
        val isNight = isNight(context)

        val fullView = buildViews(context, snapshot, accentColor, isNight, false)
        val smallView = buildViews(context, snapshot, accentColor, isNight, true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val viewMap = mapOf(
                SizeF(110f, 110f) to smallView,
                SizeF(250f, 110f) to fullView
            )
            appWidgetManager.updateAppWidget(appWidgetId, RemoteViews(viewMap))
        } else {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val view = if (minWidth < 200) smallView else fullView
            appWidgetManager.updateAppWidget(appWidgetId, view)
        }
    }

    private fun buildViews(
        context: Context,
        snapshot: AnchorSnapshot,
        accentColor: Int,
        isNight: Boolean,
        isSmall: Boolean
    ): RemoteViews {
        val layoutId = if (isSmall) R.layout.widget_expenses_small else R.layout.widget_expenses
        val views = RemoteViews(context.packageName, layoutId)

        val expensesPendingIntent = buildDeepLinkPendingIntent(context, "anchor://expenses")
        views.setOnClickPendingIntent(R.id.widget_root, expensesPendingIntent)

        val exp = snapshot.expense
        val warningColor = Color.parseColor(if (isNight) "#F2B33D" else "#D98E04")
        val dangerColor = Color.parseColor(if (isNight) "#FFFF7A7A" else "#D64545")

        if (!snapshot.signedIn) {
            views.setTextViewText(R.id.expense_remaining, "—")
            views.setTextViewText(R.id.expense_caption, context.getString(R.string.widget_sign_in_required))
            views.setProgressBar(R.id.expense_progress_bar, 100, 0, false)
        } else if (!exp.hasAllowance || exp.allowance <= 0) {
            views.setTextViewText(R.id.expense_remaining, "No Budget")
            views.setTextViewText(R.id.expense_caption, context.getString(R.string.widget_no_allowance))
            views.setProgressBar(R.id.expense_progress_bar, 100, 0, false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(
                    R.id.expense_progress_bar,
                    "setProgressTintList",
                    ColorStateList.valueOf(accentColor)
                )
            } else {
                views.setInt(R.id.expense_progress_bar, "setColorFilter", accentColor)
            }
        } else {
            views.setTextViewText(R.id.expense_remaining, formatAmount(exp.remaining, exp.currencySymbol))
            views.setTextViewText(
                R.id.expense_caption,
                "Spent ${formatAmount(exp.spent, exp.currencySymbol)} of ${formatAmount(exp.allowance, exp.currencySymbol)}"
            )

            val ratio = exp.spent / exp.allowance
            val progressPercent = ((exp.spent * 100) / exp.allowance).toInt().coerceIn(0, 100)
            val barColor = when {
                ratio > 1.0 -> dangerColor
                ratio >= 0.75 -> warningColor
                else -> accentColor
            }

            views.setProgressBar(R.id.expense_progress_bar, 100, progressPercent, false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorStateList(
                    R.id.expense_progress_bar,
                    "setProgressTintList",
                    ColorStateList.valueOf(barColor)
                )
            } else {
                views.setInt(R.id.expense_progress_bar, "setColorFilter", barColor)
            }
        }

        return views
    }
}
