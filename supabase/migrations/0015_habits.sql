-- GENERATED from build/spec.py (round L: habits). DO NOT EDIT. Owner: Manager.
-- Additive only. Safe to re-run.

create table if not exists habits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  color text,
  freq text not null default 'daily',
  days_mask integer not null default 0,
  weekly_count integer not null default 0,
  time_mode text not null default 'any',
  prayer prayer_name,
  time_of_day text,
  measure text not null default 'check',
  target integer not null default 1,
  unit text,
  goal_id uuid references goals(id) on delete set null,
  start_date date not null,
  sort_order integer not null default 0,
  active boolean not null default true
);
create index if not exists habits_user_updated_idx on habits (user_id, updated_at);
drop trigger if exists habits_set_updated on habits;
create trigger habits_set_updated before update on habits for each row execute function set_updated_at();
alter table habits enable row level security;
drop policy if exists "habits_select_own" on habits;
create policy "habits_select_own" on habits for select to authenticated using (user_id = auth.uid());
drop policy if exists "habits_insert_own" on habits;
create policy "habits_insert_own" on habits for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "habits_update_own" on habits;
create policy "habits_update_own" on habits for update to authenticated using (user_id = auth.uid());
drop policy if exists "habits_delete_own" on habits;
create policy "habits_delete_own" on habits for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.habits to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'habits') then
    alter publication supabase_realtime add table habits;
  end if;
end $$;

create table if not exists habit_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  habit_id uuid references habits(id) on delete set null,
  date date not null,
  value integer not null default 0
);
create index if not exists habit_logs_user_updated_idx on habit_logs (user_id, updated_at);
drop trigger if exists habit_logs_set_updated on habit_logs;
create trigger habit_logs_set_updated before update on habit_logs for each row execute function set_updated_at();
alter table habit_logs enable row level security;
drop policy if exists "habit_logs_select_own" on habit_logs;
create policy "habit_logs_select_own" on habit_logs for select to authenticated using (user_id = auth.uid());
drop policy if exists "habit_logs_insert_own" on habit_logs;
create policy "habit_logs_insert_own" on habit_logs for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "habit_logs_update_own" on habit_logs;
create policy "habit_logs_update_own" on habit_logs for update to authenticated using (user_id = auth.uid());
drop policy if exists "habit_logs_delete_own" on habit_logs;
create policy "habit_logs_delete_own" on habit_logs for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.habit_logs to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'habit_logs') then
    alter publication supabase_realtime add table habit_logs;
  end if;
end $$;

alter table habits drop constraint if exists habits_values_check;
alter table habits add constraint habits_values_check check (
  char_length(title) between 1 and 80
  and freq in ('daily', 'days', 'weekly') and days_mask between 0 and 127 and weekly_count between 0 and 7
  and (freq <> 'days' or days_mask > 0) and (freq <> 'weekly' or weekly_count > 0)
  and time_mode in ('any', 'prayer', 'time') and (time_mode <> 'prayer' or prayer is not null)
  and (time_of_day is null or time_of_day ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')
  and (time_mode <> 'time' or time_of_day is not null)
  and measure in ('check', 'count', 'minutes') and target >= 1 and (measure <> 'check' or target = 1));
alter table habit_logs drop constraint if exists habit_logs_value_check;
alter table habit_logs add constraint habit_logs_value_check check (value >= 0);
create index if not exists habit_logs_habit_date_idx on habit_logs (habit_id, date);

drop trigger if exists habits_same_owner on habits;
create trigger habits_same_owner before insert or update of user_id, goal_id
  on habits for each row execute function enforce_same_owner('goal_id','goals');
drop trigger if exists habit_logs_same_owner on habit_logs;
create trigger habit_logs_same_owner before insert or update of user_id, habit_id
  on habit_logs for each row execute function enforce_same_owner('habit_id','habits');
