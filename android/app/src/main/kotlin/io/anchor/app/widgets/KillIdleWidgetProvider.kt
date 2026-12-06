package io.anchor.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews
import io.anchor.app.R

class KillIdleWidgetProvider : AnchorWidgetBase() {

    override fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        snapshot: AnchorSnapshot
    ) {
        val accentColor = getAccentColor(context, snapshot.theme)
        val onAccentColor = getOnAccentColor(context, snapshot.theme)
        val isNight = isNight(context)

        val fullView = buildViews(context, snapshot, accentColor, onAccentColor, isNight, false)
        val smallView = buildViews(context, snapshot, accentColor, onAccentColor, isNight, true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val viewMap = mapOf(
                SizeF(110f, 40f) to smallView,
                SizeF(110f, 110f) to fullView
            )
            appWidgetManager.updateAppWidget(appWidgetId, RemoteViews(viewMap))
        } else {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val view = if (minHeight < 80) smallView else fullView
            appWidgetManager.updateAppWidget(appWidgetId, view)
        }
    }

    private fun buildViews(
        context: Context,
        snapshot: AnchorSnapshot,
        accentColor: Int,
        onAccentColor: Int,
        isNight: Boolean,
        isSmall: Boolean
    ): RemoteViews {
        val layoutId = if (isSmall) R.layout.widget_kill_idle_small else R.layout.widget_kill_idle
        val views = RemoteViews(context.packageName, layoutId)

        val isUnlocked = snapshot.killIdleUnlocked && snapshot.signedIn

        if (isUnlocked) {
            views.setImageViewResource(R.id.kill_idle_icon, R.drawable.ic_widget_bolt)
            views.setInt(R.id.kill_idle_icon, "setColorFilter", onAccentColor)
            views.setInt(R.id.kill_idle_icon_bg, "setBackgroundColor", accentColor)
            views.setTextViewText(R.id.kill_idle_title, "Kill Idle Time")
            views.setTextViewText(R.id.kill_idle_sub, "Ready to focus")

            val unlockPendingIntent = buildDeepLinkPendingIntent(context, "anchor://killidle")
            views.setOnClickPendingIntent(R.id.widget_root, unlockPendingIntent)
        } else {
            val cardBg = Color.parseColor(if (isNight) "#17171A" else "#F4F4F5")
            val iconTint = Color.parseColor(if (isNight) "#9A9AA3" else "#71717A")

            views.setImageViewResource(R.id.kill_idle_icon, R.drawable.ic_widget_lock)
            views.setInt(R.id.kill_idle_icon, "setColorFilter", iconTint)
            views.setInt(R.id.kill_idle_icon_bg, "setBackgroundColor", cardBg)
            views.setTextViewText(R.id.kill_idle_title, "Kill Idle Time")

            val sub = if (!snapshot.signedIn) {
                context.getString(R.string.widget_sign_in_required)
            } else if (snapshot.tasksTotal == 0) {
                "Plan today's tasks first"
            } else {
                val rem = snapshot.killIdleRemaining
                "$rem ${if (rem == 1) "task" else "tasks"} left today"
            }
            views.setTextViewText(R.id.kill_idle_sub, sub)

            val homePendingIntent = buildDeepLinkPendingIntent(context, "anchor://home")
            views.setOnClickPendingIntent(R.id.widget_root, homePendingIntent)
        }

        return views
    }
}
