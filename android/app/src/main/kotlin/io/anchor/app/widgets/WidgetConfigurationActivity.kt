package io.anchor.app.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.CheckBox
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.TextView
import es.antonborri.home_widget.HomeWidgetPlugin
import io.anchor.app.R

class WidgetConfigurationActivity : Activity() {

    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var widgetClassName: String = ""

    private val subjectCheckBoxes = mutableListOf<CheckBox>()
    private val habitCheckBoxes = mutableListOf<CheckBox>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        setContentView(R.layout.activity_widget_config)

        val appWidgetManager = AppWidgetManager.getInstance(this)
        val info = appWidgetManager.getAppWidgetInfo(appWidgetId)
        widgetClassName = info?.provider?.className ?: ""

        setupViews()
    }

    private fun setupViews() {
        val titleView = findViewById<TextView>(R.id.config_title)
        val subtitleView = findViewById<TextView>(R.id.config_subtitle)

        val sectionTodayTasks = findViewById<LinearLayout>(R.id.section_today_tasks)
        val sectionAcademic = findViewById<LinearLayout>(R.id.section_academic)
        val sectionHabits = findViewById<LinearLayout>(R.id.section_habits)
        val sectionPrivacy = findViewById<LinearLayout>(R.id.section_privacy)
        val sectionTextSize = findViewById<LinearLayout>(R.id.config_section_text_size)

        val prefs = HomeWidgetPlugin.getData(this)
        val snapshot = AnchorWidgetBase.parseSnapshot(prefs)

        when {
            widgetClassName.contains("TodayTasks") -> {
                titleView.text = "Today's Tasks"
                subtitleView.text = "Task list options"
                sectionTodayTasks.visibility = View.VISIBLE
                sectionTextSize.visibility = View.VISIBLE

                val checkCompleted = findViewById<CheckBox>(R.id.config_check_show_completed)
                checkCompleted.isChecked = WidgetConfigStore.getShowCompleted(this, appWidgetId)

                val rows = WidgetConfigStore.getMaxRows(this, appWidgetId, 5)
                when (rows) {
                    3 -> findViewById<RadioButton>(R.id.radio_rows_3).isChecked = true
                    8 -> findViewById<RadioButton>(R.id.radio_rows_8).isChecked = true
                    else -> findViewById<RadioButton>(R.id.radio_rows_5).isChecked = true
                }
            }
            widgetClassName.contains("UpcomingExams") -> {
                titleView.text = "Upcoming Exams"
                subtitleView.text = "Academic options"
                sectionAcademic.visibility = View.VISIBLE
                sectionTextSize.visibility = View.VISIBLE
                setupAcademicSubjects(snapshot)
            }
            widgetClassName.contains("AssignmentsDue") -> {
                titleView.text = "Assignments Due"
                subtitleView.text = "Academic options"
                sectionAcademic.visibility = View.VISIBLE
                sectionTextSize.visibility = View.VISIBLE
                setupAcademicSubjects(snapshot)
            }
            widgetClassName.contains("HabitChecklist") -> {
                titleView.text = "Habit Checklist"
                subtitleView.text = "Habit chips options"
                sectionHabits.visibility = View.VISIBLE
                setupHabitOptions(snapshot)
            }
            widgetClassName.contains("ExpenseBalance") || widgetClassName.contains("SpendingBar") -> {
                titleView.text = if (widgetClassName.contains("ExpenseBalance")) "Balance" else "Spending Bar"
                subtitleView.text = "Expense options"
                sectionPrivacy.visibility = View.VISIBLE

                val checkPrivacy = findViewById<CheckBox>(R.id.config_check_hide_amounts)
                checkPrivacy.isChecked = WidgetConfigStore.getHideAmounts(this, appWidgetId)
            }
            else -> {
                titleView.text = "Widget Settings"
                subtitleView.text = "Appearance options"
            }
        }

        // Appearance
        val bgStyle = WidgetConfigStore.getBackgroundStyle(this, appWidgetId)
        when (bgStyle) {
            "soft" -> findViewById<RadioButton>(R.id.radio_bg_soft).isChecked = true
            "transparent" -> findViewById<RadioButton>(R.id.radio_bg_transparent).isChecked = true
            else -> findViewById<RadioButton>(R.id.radio_bg_solid).isChecked = true
        }

        val textSize = WidgetConfigStore.getTextSize(this, appWidgetId)
        when (textSize) {
            "large" -> findViewById<RadioButton>(R.id.radio_text_large).isChecked = true
            else -> findViewById<RadioButton>(R.id.radio_text_normal).isChecked = true
        }

        findViewById<Button>(R.id.config_btn_cancel).setOnClickListener {
            finish()
        }

        findViewById<Button>(R.id.config_btn_save).setOnClickListener {
            saveAndFinish()
        }
    }

    private fun setupAcademicSubjects(snapshot: AnchorSnapshot) {
        val container = findViewById<LinearLayout>(R.id.config_subjects_container)
        container.removeAllViews()
        subjectCheckBoxes.clear()

        val allSubjects = (snapshot.exams.map { it.subject } + snapshot.assignments.map { it.subject })
            .filter { it.isNotEmpty() }
            .distinct()

        val selectedSubjects = WidgetConfigStore.getSubjectsFilter(this, appWidgetId)

        if (allSubjects.isEmpty()) {
            val emptyNotice = TextView(this).apply {
                text = "All subjects included (no specific subjects found yet)"
                setTextColor(getColor(R.color.widget_text_muted))
                textSize = 13f
            }
            container.addView(emptyNotice)
        } else {
            for (subj in allSubjects) {
                val cb = CheckBox(this).apply {
                    text = subj
                    setTextColor(getColor(R.color.widget_text_primary))
                    isChecked = selectedSubjects.isEmpty() || selectedSubjects.contains(subj)
                }
                subjectCheckBoxes.add(cb)
                container.addView(cb)
            }
        }

        val items = WidgetConfigStore.getMaxRows(this, appWidgetId, 3)
        if (items == 5) {
            findViewById<RadioButton>(R.id.radio_items_5).isChecked = true
        } else {
            findViewById<RadioButton>(R.id.radio_items_3).isChecked = true
        }
    }

    private fun setupHabitOptions(snapshot: AnchorSnapshot) {
        val container = findViewById<LinearLayout>(R.id.config_habits_container)
        container.removeAllViews()
        habitCheckBoxes.clear()

        val selectedHabits = WidgetConfigStore.getHabitsFilter(this, appWidgetId)

        if (snapshot.habits.isEmpty()) {
            val emptyNotice = TextView(this).apply {
                text = "All habits included (no habits created yet)"
                setTextColor(getColor(R.color.widget_text_muted))
                textSize = 13f
            }
            container.addView(emptyNotice)
        } else {
            for (h in snapshot.habits) {
                val cb = CheckBox(this).apply {
                    text = h.name
                    tag = h.id
                    setTextColor(getColor(R.color.widget_text_primary))
                    isChecked = selectedHabits.isEmpty() || selectedHabits.contains(h.id)
                }
                habitCheckBoxes.add(cb)
                container.addView(cb)
            }
        }

        val maxChips = WidgetConfigStore.getMaxChips(this, appWidgetId, 6)
        when (maxChips) {
            3 -> findViewById<RadioButton>(R.id.radio_chips_3).isChecked = true
            4 -> findViewById<RadioButton>(R.id.radio_chips_4).isChecked = true
            else -> findViewById<RadioButton>(R.id.radio_chips_6).isChecked = true
        }
    }

    private fun saveAndFinish() {
        // Save today's tasks config
        if (widgetClassName.contains("TodayTasks")) {
            val showCompleted = findViewById<CheckBox>(R.id.config_check_show_completed).isChecked
            WidgetConfigStore.setShowCompleted(this, appWidgetId, showCompleted)

            val maxRows = when {
                findViewById<RadioButton>(R.id.radio_rows_3).isChecked -> 3
                findViewById<RadioButton>(R.id.radio_rows_8).isChecked -> 8
                else -> 5
            }
            WidgetConfigStore.setMaxRows(this, appWidgetId, maxRows)
        }

        // Save academic config
        if (widgetClassName.contains("UpcomingExams") || widgetClassName.contains("AssignmentsDue")) {
            val chosen = subjectCheckBoxes.filter { it.isChecked }.map { it.text.toString() }.toSet()
            WidgetConfigStore.setSubjectsFilter(this, appWidgetId, chosen)

            val maxItems = if (findViewById<RadioButton>(R.id.radio_items_5).isChecked) 5 else 3
            WidgetConfigStore.setMaxRows(this, appWidgetId, maxItems)
        }

        // Save habits config
        if (widgetClassName.contains("HabitChecklist")) {
            val chosen = habitCheckBoxes.filter { it.isChecked }.map { (it.tag as? String) ?: it.text.toString() }.toSet()
            WidgetConfigStore.setHabitsFilter(this, appWidgetId, chosen)

            val maxChips = when {
                findViewById<RadioButton>(R.id.radio_chips_3).isChecked -> 3
                findViewById<RadioButton>(R.id.radio_chips_4).isChecked -> 4
                else -> 6
            }
            WidgetConfigStore.setMaxChips(this, appWidgetId, maxChips)
        }

        // Save expense privacy config
        if (widgetClassName.contains("ExpenseBalance") || widgetClassName.contains("SpendingBar")) {
            val hideAmounts = findViewById<CheckBox>(R.id.config_check_hide_amounts).isChecked
            WidgetConfigStore.setHideAmounts(this, appWidgetId, hideAmounts)
        }

        // Save Appearance
        val bgStyle = when {
            findViewById<RadioButton>(R.id.radio_bg_soft).isChecked -> "soft"
            findViewById<RadioButton>(R.id.radio_bg_transparent).isChecked -> "transparent"
            else -> "solid"
        }
        WidgetConfigStore.setBackgroundStyle(this, appWidgetId, bgStyle)

        val textSize = if (findViewById<RadioButton>(R.id.radio_text_large).isChecked) "large" else "normal"
        WidgetConfigStore.setTextSize(this, appWidgetId, textSize)

        // Trigger widget update
        val appWidgetManager = AppWidgetManager.getInstance(this)
        val prefs = HomeWidgetPlugin.getData(this)
        val snapshot = AnchorWidgetBase.parseSnapshot(prefs)

        when {
            widgetClassName.contains("TodayTasks") -> TodayTasksWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
            widgetClassName.contains("UpcomingExams") -> UpcomingExamsWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
            widgetClassName.contains("AssignmentsDue") -> AssignmentsDueWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
            widgetClassName.contains("HabitChecklist") -> HabitChecklistWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
            widgetClassName.contains("ExpenseBalance") -> ExpenseBalanceWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
            widgetClassName.contains("SpendingBar") -> SpendingBarWidgetProvider().updateAppWidget(this, appWidgetManager, appWidgetId, snapshot)
        }

        val resultValue = Intent().apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        }
        setResult(RESULT_OK, resultValue)
        finish()
    }
}
