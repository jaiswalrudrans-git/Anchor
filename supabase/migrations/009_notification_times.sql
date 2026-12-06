-- =============================================================================
-- Migration: 009_notification_times.sql
-- Additive per-item notification timing columns for Notifications V2.
-- Safe, idempotent, non-destructive migration.
-- =============================================================================

-- 1. Tasks (public.todos): optional reminder time of day (date = scheduled_date)
alter table public.todos
    add column if not exists remind_time time;

-- 2. Assignments & Exams (public.academic_items): optional extra reminder timestamp
alter table public.academic_items
    add column if not exists remind_at timestamptz;

-- 3. Habits (public.habits): per-habit reminder schedule
alter table public.habits
    add column if not exists reminder_enabled boolean not null default false,
    add column if not exists reminder_time time,
    add column if not exists reminder_repeat_count smallint,
    add column if not exists reminder_until time;

alter table public.habits
    drop constraint if exists habits_reminder_repeat_count_check;
alter table public.habits
    add constraint habits_reminder_repeat_count_check
    check (reminder_repeat_count is null or reminder_repeat_count between 1 and 6);

alter table public.habits
    drop constraint if exists habits_reminder_until_check;
alter table public.habits
    add constraint habits_reminder_until_check
    check (
        reminder_repeat_count is null
        or reminder_repeat_count = 1
        or (
            reminder_until is not null
            and reminder_time is not null
            and reminder_until > reminder_time
        )
    );
