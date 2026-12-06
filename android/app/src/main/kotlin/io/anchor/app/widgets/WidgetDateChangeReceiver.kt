package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import es.antonborri.home_widget.HomeWidgetPlugin

class WidgetDateChangeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_DATE_CHANGED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_BOOT_COMPLETED
        ) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val prefs = HomeWidgetPlugin.getData(context)
            val snapshot = AnchorWidgetBase.parseSnapshot(prefs)

            val providers = listOf(
                Pair(TodayTasksWidgetProvider::class.java, TodayTasksWidgetProvider()),
                Pair(TaskProgressWidgetProvider::class.java, TaskProgressWidgetProvider()),
                Pair(AddTaskWidgetProvider::class.java, AddTaskWidgetProvider()),
                Pair(UpcomingExamsWidgetProvider::class.java, UpcomingExamsWidgetProvider()),
                Pair(AssignmentsDueWidgetProvider::class.java, AssignmentsDueWidgetProvider()),
                Pair(AddAcademicWidgetProvider::class.java, AddAcademicWidgetProvider()),
                Pair(KillIdleWidgetProvider::class.java, KillIdleWidgetProvider()),
                Pair(ExpenseBalanceWidgetProvider::class.java, ExpenseBalanceWidgetProvider()),
                Pair(SpendingBarWidgetProvider::class.java, SpendingBarWidgetProvider()),
                Pair(AddExpenseWidgetProvider::class.java, AddExpenseWidgetProvider()),
                Pair(HabitChecklistWidgetProvider::class.java, HabitChecklistWidgetProvider()),
                Pair(HabitStreaksWidgetProvider::class.java, HabitStreaksWidgetProvider())
            )

            for ((cls, provider) in providers) {
                val ids = appWidgetManager.getAppWidgetIds(ComponentName(context, cls))
                for (id in ids) {
                    provider.updateAppWidget(context, appWidgetManager, id, snapshot)
                }
            }
        }
    }
}
