-- =============================================================================
-- Migration: 007_savings_goals.sql
-- Savings Goals ("Dream Buys") replacing legacy Savings Locker
-- Safe, idempotent, non-destructive migration
-- =============================================================================

-- 1. Table: savings_goals
create table if not exists public.savings_goals (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    name text not null check (char_length(name) between 1 and 40),
    target_amount numeric(12,2) check (target_amount is null or target_amount > 0),
    saved_amount numeric(12,2) not null default 0 check (saved_amount >= 0),
    icon_key text,
    is_general boolean not null default false,
    is_featured boolean not null default false,
    status text not null default 'active' check (status in ('active', 'achieved')),
    achieved_at timestamptz,
    sort_order integer not null default 0,
    created_at timestamptz not null default now(),
    constraint check_general_target check (is_general or target_amount is not null)
);

-- Row Level Security
alter table public.savings_goals enable row level security;
drop policy if exists "savings_goals_user_policy" on public.savings_goals;
create policy "savings_goals_user_policy" on public.savings_goals
    for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Partial Unique Indexes
create unique index if not exists idx_savings_goals_general on public.savings_goals (user_id) where (is_general = true);
create unique index if not exists idx_savings_goals_featured on public.savings_goals (user_id) where (is_featured = true and status = 'active');
create index if not exists idx_savings_goals_user_status on public.savings_goals (user_id, status);

-- 2. Modify expense_transactions
alter table public.expense_transactions
    add column if not exists goal_id uuid references public.savings_goals(id) on delete set null;

create index if not exists idx_expense_transactions_goal_id on public.expense_transactions(goal_id);

-- Safely relax/update tx_type check constraint
alter table public.expense_transactions drop constraint if exists expense_transactions_tx_type_check;
alter table public.expense_transactions
    add constraint expense_transactions_tx_type_check
    check (tx_type in ('spent', 'received', 'saved', 'goal_in', 'goal_out', 'goal_bought'));

-- Deprecate total_savings in expense_settings without dropping column
comment on column public.expense_settings.total_savings is 'DEPRECATED: Saved amounts now live in savings_goals table with is_general = true';

-- 3. Data Migration: Migrate legacy total_savings to General savings goal
insert into public.savings_goals (user_id, name, target_amount, saved_amount, icon_key, is_general, is_featured, status)
select
    es.user_id,
    'General savings',
    null,
    coalesce(es.total_savings, 0),
    'savings',
    true,
    false,
    'active'
from public.expense_settings es
where not exists (
    select 1 from public.savings_goals sg
    where sg.user_id = es.user_id and sg.is_general = true
);

-- 4. Atomic RPC Functions for Savings Goals

-- 4a. goal_add
create or replace function public.goal_add(
    goal_id uuid,
    amount numeric,
    tx_date timestamptz default now()
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_goal public.savings_goals%rowtype;
    v_tx_id uuid;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    if amount <= 0 then
        raise exception 'Amount must be greater than zero';
    end if;

    select * into v_goal
    from public.savings_goals
    where id = goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Savings goal not found or unauthorized';
    end if;

    if v_goal.status != 'active' then
        raise exception 'Cannot add funds to an achieved goal';
    end if;

    -- Update goal saved amount
    update public.savings_goals
    set saved_amount = saved_amount + amount
    where id = goal_id;

    -- Insert ledger row
    insert into public.expense_transactions (
        user_id,
        title,
        category,
        amount,
        tx_type,
        tx_date,
        goal_id
    ) values (
        v_user_id,
        'To ' || v_goal.name,
        'General',
        amount,
        'goal_in',
        coalesce(tx_date, now()),
        goal_id
    ) returning id into v_tx_id;

    return jsonb_build_object(
        'success', true,
        'goal_id', goal_id,
        'saved_amount', v_goal.saved_amount + amount,
        'transaction_id', v_tx_id
    );
end;
$$;

-- 4b. goal_take_out
create or replace function public.goal_take_out(
    goal_id uuid,
    amount numeric,
    tx_date timestamptz default now()
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_goal public.savings_goals%rowtype;
    v_tx_id uuid;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    if amount <= 0 then
        raise exception 'Amount must be greater than zero';
    end if;

    select * into v_goal
    from public.savings_goals
    where id = goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Savings goal not found or unauthorized';
    end if;

    if v_goal.saved_amount < amount then
        raise exception 'Cannot take out more than saved (available: %)', v_goal.saved_amount;
    end if;

    -- Update goal saved amount
    update public.savings_goals
    set saved_amount = saved_amount - amount
    where id = goal_id;

    -- Insert ledger row
    insert into public.expense_transactions (
        user_id,
        title,
        category,
        amount,
        tx_type,
        tx_date,
        goal_id
    ) values (
        v_user_id,
        'From ' || v_goal.name,
        'General',
        amount,
        'goal_out',
        coalesce(tx_date, now()),
        goal_id
    ) returning id into v_tx_id;

    return jsonb_build_object(
        'success', true,
        'goal_id', goal_id,
        'saved_amount', v_goal.saved_amount - amount,
        'transaction_id', v_tx_id
    );
end;
$$;

-- 4c. goal_move
create or replace function public.goal_move(
    from_goal_id uuid,
    to_goal_id uuid,
    amount numeric
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_from_goal public.savings_goals%rowtype;
    v_to_goal public.savings_goals%rowtype;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    if from_goal_id = to_goal_id then
        raise exception 'Cannot move money to the same goal';
    end if;

    if amount <= 0 then
        raise exception 'Amount must be greater than zero';
    end if;

    select * into v_from_goal
    from public.savings_goals
    where id = from_goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Source goal not found or unauthorized';
    end if;

    select * into v_to_goal
    from public.savings_goals
    where id = to_goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Target goal not found or unauthorized';
    end if;

    if v_from_goal.saved_amount < amount then
        raise exception 'Insufficient balance in source goal';
    end if;

    if v_to_goal.status != 'active' then
        raise exception 'Cannot move money to an achieved goal';
    end if;

    update public.savings_goals
    set saved_amount = saved_amount - amount
    where id = from_goal_id;

    update public.savings_goals
    set saved_amount = saved_amount + amount
    where id = to_goal_id;

    return jsonb_build_object(
        'success', true,
        'from_goal_id', from_goal_id,
        'from_saved_amount', v_from_goal.saved_amount - amount,
        'to_goal_id', to_goal_id,
        'to_saved_amount', v_to_goal.saved_amount + amount
    );
end;
$$;

-- 4d. goal_mark_bought
create or replace function public.goal_mark_bought(
    goal_id uuid,
    tx_date timestamptz default now()
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_goal public.savings_goals%rowtype;
    v_next_goal_id uuid;
    v_tx_id uuid;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    select * into v_goal
    from public.savings_goals
    where id = goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Savings goal not found or unauthorized';
    end if;

    if v_goal.is_general then
        raise exception 'General savings cannot be marked as bought';
    end if;

    if v_goal.status = 'achieved' then
        raise exception 'Goal is already achieved';
    end if;

    -- Mark goal achieved
    update public.savings_goals
    set status = 'achieved',
        achieved_at = coalesce(tx_date, now()),
        is_featured = false
    where id = goal_id;

    -- Record neutral ledger / history entry (tx_type = 'goal_bought')
    insert into public.expense_transactions (
        user_id,
        title,
        category,
        amount,
        tx_type,
        tx_date,
        goal_id
    ) values (
        v_user_id,
        'Bought: ' || v_goal.name,
        'General',
        v_goal.saved_amount,
        'goal_bought',
        coalesce(tx_date, now()),
        goal_id
    ) returning id into v_tx_id;

    -- If this was featured, feature next active goal if any
    if v_goal.is_featured then
        select id into v_next_goal_id
        from public.savings_goals
        where user_id = v_user_id
          and status = 'active'
          and not is_general
          and id != goal_id
        order by sort_order asc, created_at asc
        limit 1;

        if v_next_goal_id is not null then
            update public.savings_goals
            set is_featured = true
            where id = v_next_goal_id;
        end if;
    end if;

    return jsonb_build_object(
        'success', true,
        'goal_id', goal_id,
        'featured_goal_id', v_next_goal_id,
        'transaction_id', v_tx_id
    );
end;
$$;

-- 4e. goal_delete
create or replace function public.goal_delete(
    goal_id uuid
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_goal public.savings_goals%rowtype;
    v_next_goal_id uuid;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    select * into v_goal
    from public.savings_goals
    where id = goal_id and user_id = v_user_id;

    if not found then
        raise exception 'Savings goal not found or unauthorized';
    end if;

    if v_goal.is_general then
        raise exception 'General savings cannot be deleted';
    end if;

    -- Move money to General savings (never loses money)
    if v_goal.saved_amount > 0 then
        update public.savings_goals
        set saved_amount = saved_amount + v_goal.saved_amount
        where user_id = v_user_id and is_general = true;
    end if;

    -- If this was featured, feature next active goal if any
    if v_goal.is_featured then
        select id into v_next_goal_id
        from public.savings_goals
        where user_id = v_user_id
          and status = 'active'
          and not is_general
          and id != goal_id
        order by sort_order asc, created_at asc
        limit 1;

        if v_next_goal_id is not null then
            update public.savings_goals
            set is_featured = true
            where id = v_next_goal_id;
        end if;
    end if;

    -- Delete goal row
    delete from public.savings_goals
    where id = goal_id;

    return jsonb_build_object(
        'success', true,
        'deleted_goal_id', goal_id,
        'transferred_to_general', v_goal.saved_amount,
        'next_featured_id', v_next_goal_id
    );
end;
$$;

-- 4f. goal_reverse_transaction
create or replace function public.goal_reverse_transaction(
    p_tx_id uuid
) returns jsonb
language plpgsql
security invoker
as $$
declare
    v_user_id uuid := auth.uid();
    v_tx public.expense_transactions%rowtype;
begin
    if v_user_id is null then
        raise exception 'Not authenticated';
    end if;

    select * into v_tx
    from public.expense_transactions
    where id = p_tx_id and user_id = v_user_id;

    if not found then
        raise exception 'Transaction not found or unauthorized';
    end if;

    if v_tx.goal_id is not null then
        if v_tx.tx_type = 'goal_in' then
            -- Reversing a contribution: deduct amount from goal
            update public.savings_goals
            set saved_amount = greatest(0, saved_amount - v_tx.amount)
            where id = v_tx.goal_id and user_id = v_user_id;
        elsif v_tx.tx_type = 'goal_out' then
            -- Reversing a withdrawal: add amount back to goal
            update public.savings_goals
            set saved_amount = saved_amount + v_tx.amount
            where id = v_tx.goal_id and user_id = v_user_id;
        end if;
    end if;

    delete from public.expense_transactions
    where id = p_tx_id;

    return jsonb_build_object('success', true, 'deleted_tx_id', p_tx_id);
end;
$$;
