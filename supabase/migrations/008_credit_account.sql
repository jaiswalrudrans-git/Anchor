-- =============================================================================
-- Migration: 008_credit_account.sql
-- Additive Credit account support on expense_transactions, credit_settings table,
-- and credit summary columns on expense_month_summaries.
-- Safe, idempotent, non-destructive migration.
-- =============================================================================

-- 1. Add account column & indexes to expense_transactions
alter table public.expense_transactions
    add column if not exists account text not null default 'debit';

alter table public.expense_transactions
    drop constraint if exists expense_transactions_account_check;
alter table public.expense_transactions
    add constraint expense_transactions_account_check
    check (account in ('debit', 'credit'));

create index if not exists idx_expense_transactions_user_account_tx_date
    on public.expense_transactions(user_id, account, tx_date);

-- 2. Safely relax tx_type check constraint to include 'credit_payment'
alter table public.expense_transactions
    drop constraint if exists expense_transactions_tx_type_check;
alter table public.expense_transactions
    add constraint expense_transactions_tx_type_check
    check (tx_type in (
        'spent',
        'received',
        'saved',
        'goal_in',
        'goal_out',
        'goal_bought',
        'credit_payment'
    ));

-- Enforce valid account/type combinations:
-- - credit_payment rows must belong to account = 'credit'
-- - goal/saved rows must belong to account = 'debit'
alter table public.expense_transactions
    drop constraint if exists expense_transactions_account_tx_type_check;
alter table public.expense_transactions
    add constraint expense_transactions_account_tx_type_check
    check (
        (tx_type != 'credit_payment' or account = 'credit')
        and (tx_type not in ('saved', 'goal_in', 'goal_out', 'goal_bought') or account = 'debit')
    );

-- 3. New table: credit_settings (optional limit and bill due day)
create table if not exists public.credit_settings (
    user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
    credit_limit numeric(12,2) check (credit_limit is null or credit_limit > 0),
    bill_due_day smallint check (bill_due_day between 1 and 31),
    updated_at timestamptz not null default now()
);

alter table public.credit_settings enable row level security;

drop policy if exists "credit_settings_user_policy" on public.credit_settings;
drop policy if exists "credit_settings_select_own" on public.credit_settings;
drop policy if exists "credit_settings_insert_own" on public.credit_settings;
drop policy if exists "credit_settings_update_own" on public.credit_settings;
drop policy if exists "credit_settings_delete_own" on public.credit_settings;

create policy "credit_settings_select_own" on public.credit_settings
    for select using (auth.uid() = user_id);
create policy "credit_settings_insert_own" on public.credit_settings
    for insert with check (auth.uid() = user_id);
create policy "credit_settings_update_own" on public.credit_settings
    for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "credit_settings_delete_own" on public.credit_settings
    for delete using (auth.uid() = user_id);

-- 4. Monthly snapshot credit columns on expense_month_summaries
alter table public.expense_month_summaries
    add column if not exists credit_taken numeric not null default 0,
    add column if not exists credit_repaid numeric not null default 0,
    add column if not exists credit_owed_end numeric not null default 0;
