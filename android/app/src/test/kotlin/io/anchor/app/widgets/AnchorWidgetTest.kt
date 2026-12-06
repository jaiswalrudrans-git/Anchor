package io.anchor.app.widgets

import android.content.SharedPreferences
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.Mockito.mock
import org.mockito.Mockito.verify
import org.mockito.Mockito.`when`
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

class AnchorWidgetTest {

    @Test
    fun testParseSnapshotValidJson() {
        val json = """
        {
            "schema": 1,
            "signed_in": true,
            "updated_at": "2026-11-24T12:00:00Z",
            "tasks_today": [
                {"id": "t1", "title": "Math assignment", "done": true},
                {"id": "t2", "title": "Physics lab", "done": false}
            ],
            "tasks_total": 2,
            "tasks_done": 1,
            "kill_idle_unlocked": false,
            "kill_idle_remaining": 1,
            "exams": [
                {"id": "e1", "title": "Calculus", "subject": "MATH", "date": "2026-11-30"}
            ],
            "assignments": [
                {"id": "a1", "title": "Draft", "subject": "ENG", "date": "2026-11-25"}
            ],
            "expense": {
                "allowance": 5000.0,
                "spent": 2000.0,
                "remaining": 3000.0,
                "currency_symbol": "₹",
                "has_allowance": true
            },
            "habits": [
                {
                    "id": "h1",
                    "name": "Workout",
                    "icon_key": "fitness",
                    "done_today": true,
                    "streak": 5,
                    "past_7_days": [true, true, false, true, true, false, true]
                }
            ],
            "theme": {
                "accent_light": "#7556E8",
                "accent_dark": "#A68BFF",
                "on_accent_light": "#FFFFFF",
                "on_accent_dark": "#111111",
                "accent_soft_light": "#ECE7FC",
                "accent_soft_dark": "#2B2245"
            }
        }
        """.trimIndent()

        val snapshot = AnchorWidgetBase.parseSnapshotJson(json)
        assertEquals(1, snapshot.schema)
        assertTrue(snapshot.signedIn)
        assertEquals(2, snapshot.tasksToday.size)
        assertEquals("Math assignment", snapshot.tasksToday[0].title)
        assertTrue(snapshot.tasksToday[0].done)
        assertFalse(snapshot.tasksToday[1].done)
        assertEquals(2, snapshot.tasksTotal)
        assertEquals(1, snapshot.tasksDone)
        assertFalse(snapshot.killIdleUnlocked)
        assertEquals(1, snapshot.exams.size)
        assertEquals("MATH", snapshot.exams[0].subject)
        assertEquals(5000.0, snapshot.expense.allowance, 0.001)
        assertEquals(3000.0, snapshot.expense.remaining, 0.001)
        assertEquals("₹", snapshot.expense.currencySymbol)
        assertEquals(1, snapshot.habits.size)
        assertEquals(5, snapshot.habits[0].streak)
        assertEquals(7, snapshot.habits[0].past7Days.size)
        assertTrue(snapshot.habits[0].past7Days[0])
        assertFalse(snapshot.habits[0].past7Days[2])
        assertEquals("#7556E8", snapshot.theme.accentLight)
    }

    @Test
    fun testParseSnapshotMissingAndExtraFields() {
        val minimalJson = """{"schema": 1, "signed_in": true, "extra_field": "ignore_me"}"""
        val snapshot = AnchorWidgetBase.parseSnapshotJson(minimalJson)

        assertEquals(1, snapshot.schema)
        assertTrue(snapshot.signedIn)
        assertEquals(0, snapshot.tasksToday.size)
        assertEquals(0, snapshot.tasksTotal)
        assertEquals(0, snapshot.tasksDone)
        assertFalse(snapshot.killIdleUnlocked)
        assertEquals(0, snapshot.exams.size)
        assertEquals(0, snapshot.assignments.size)
        assertFalse(snapshot.expense.hasAllowance)
        assertEquals(0, snapshot.habits.size)
        assertNotNull(snapshot.theme)
    }

    @Test
    fun testParseSnapshotMalformedJson() {
        val malformed = "this is not json {{"
        val snapshot = AnchorWidgetBase.parseSnapshotJson(malformed)

        assertFalse(snapshot.signedIn)
        assertEquals(0, snapshot.tasksTotal)
        assertEquals(0, snapshot.tasksToday.size)
    }

    @Test
    fun testDefaultSignedOutSnapshotForAll12Widgets() {
        val defaultSnapshot = AnchorWidgetBase.defaultSignedOutSnapshot()
        assertFalse(defaultSnapshot.signedIn)
        assertTrue(defaultSnapshot.tasksToday.isEmpty())
        assertEquals(0, defaultSnapshot.tasksTotal)
        assertEquals(0, defaultSnapshot.tasksDone)
        assertFalse(defaultSnapshot.killIdleUnlocked)
        assertTrue(defaultSnapshot.exams.isEmpty())
        assertTrue(defaultSnapshot.assignments.isEmpty())
        assertFalse(defaultSnapshot.expense.hasAllowance)
        assertEquals(0.0, defaultSnapshot.expense.remaining, 0.001)
        assertTrue(defaultSnapshot.habits.isEmpty())
    }

    @Test
    fun testComputeRelativeDate() {
        val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault())

        val todayCal = Calendar.getInstance()
        val todayStr = sdf.format(todayCal.time)
        val (todayLabel, todayOverdue) = AnchorWidgetBase.computeRelativeDate(todayStr)
        assertEquals("Today", todayLabel)
        assertFalse(todayOverdue)

        val tomorrowCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, 1) }
        val tomorrowStr = sdf.format(tomorrowCal.time)
        val (tomorrowLabel, tomorrowOverdue) = AnchorWidgetBase.computeRelativeDate(tomorrowStr)
        assertEquals("Tomorrow", tomorrowLabel)
        assertFalse(tomorrowOverdue)

        val in3DaysCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, 3) }
        val in3DaysStr = sdf.format(in3DaysCal.time)
        val (in3DaysLabel, in3DaysOverdue) = AnchorWidgetBase.computeRelativeDate(in3DaysStr)
        assertEquals("in 3 days", in3DaysLabel)
        assertFalse(in3DaysOverdue)

        val yesterdayCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -1) }
        val yesterdayStr = sdf.format(yesterdayCal.time)
        val (yesterdayLabel, yesterdayOverdue) = AnchorWidgetBase.computeRelativeDate(yesterdayStr)
        assertEquals("Yesterday", yesterdayLabel)
        assertTrue(yesterdayOverdue)

        val overdueCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -4) }
        val overdueStr = sdf.format(overdueCal.time)
        val (overdueLabel, overdueBool) = AnchorWidgetBase.computeRelativeDate(overdueStr)
        assertEquals("Overdue (4d ago)", overdueLabel)
        assertTrue(overdueBool)
    }

    @Test
    fun testMaskAmount() {
        val masked = AnchorWidgetBase.maskAmount("₹")
        assertEquals("₹ ••••••", masked)

        val maskedDollar = AnchorWidgetBase.maskAmount("$")
        assertEquals("$ ••••••", maskedDollar)
    }

    @Test
    fun testClearConfigCleansOnlyTargetWidget() {
        val mockPrefs = mock(SharedPreferences::class.java)
        val mockEditor = mock(SharedPreferences.Editor::class.java)

        val allKeys = mapOf(
            "101_show_completed" to true,
            "101_max_rows" to 5,
            "101_bg_style" to "soft",
            "202_show_completed" to false,
            "202_bg_style" to "solid"
        )

        `when`(mockPrefs.all).thenReturn(allKeys as Map<String, Any>)
        `when`(mockPrefs.edit()).thenReturn(mockEditor)
        `when`(mockEditor.remove("101_show_completed")).thenReturn(mockEditor)
        `when`(mockEditor.remove("101_max_rows")).thenReturn(mockEditor)
        `when`(mockEditor.remove("101_bg_style")).thenReturn(mockEditor)

        WidgetConfigStore.clearConfig(mockPrefs, 101)

        verify(mockEditor).remove("101_show_completed")
        verify(mockEditor).remove("101_max_rows")
        verify(mockEditor).remove("101_bg_style")
        verify(mockEditor).apply()
    }
}
