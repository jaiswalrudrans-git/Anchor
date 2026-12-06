package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import io.anchor.app.R

class ExpenseBalanceWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_expense_balance)

        // Background style
        val bgStyle = WidgetConfigStore.getBackgroundStyle(context, appWidgetId)
        views.setInt(R.id.widget_root, "setBackgroundResource", getBackgroundDrawable(bgStyle))

        val expensePendingIntent = buildDeepLinkPendingIntent(context, "anchor://expenses")
        views.setOnClickPendingIntent(R.id.widget_root, expensePendingIntent)

        val hideAmounts = WidgetConfigStore.getHideAmounts(context, appWidgetId)
        val expense = snapshot.expense

        if (!snapshot.signedIn) {
            views.setTextViewText(R.id.expense_balance_amount, "—")
            views.setTextViewText(R.id.expense_balance_sub, context.getString(R.string.widget_sign_in_required))
        } else if (!expense.hasAllowance) {
            views.setTextViewText(R.id.expense_balance_amount, "—")
            views.setTextViewText(R.id.expense_balance_sub, context.getString(R.string.widget_no_allowance))
        } else {
            if (hideAmounts) {
                views.setTextViewText(R.id.expense_balance_amount, maskAmount(expense.currencySymbol))
                views.setTextViewText(R.id.expense_balance_sub, "Spent ••• of •••")
            } else {
                views.setTextViewText(
                    R.id.expense_balance_amount,
                    formatAmount(expense.remaining, expense.currencySymbol)
                )
                views.setTextViewText(
                    R.id.expense_balance_sub,
                    "Spent ${formatAmount(expense.spent, expense.currencySymbol)} of ${formatAmount(expense.allowance, expense.currencySymbol)}"
                )
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
