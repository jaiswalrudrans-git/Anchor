-- Migration: 006_habit_frequency_notes.sql
-- Adds frequency settings (days_per_week, scheduled_days) to habits and notes to habit_logs.

alter table public.habits
  add column if not exists days_per_week smallint not null default 7 check (days_per_week between 1 and 7),
  add column if not exists scheduled_days smallint[];

alter table public.habit_logs
  add column if not exists note text check (char_length(note) <= 280);
