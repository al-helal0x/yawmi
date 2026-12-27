-- GENERATED from build/spec.py (round M: routine steps). DO NOT EDIT. Owner: Manager.
-- Additive only. Safe to re-run.

create table if not exists step_lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  start_time text not null,
  days_mask integer not null default 127,
  steps jsonb not null default '{"items":[]}',
  start_date date not null,
  sort_order integer not null default 0,
  active boolean not null default true
);
create index if not exists step_lists_user_updated_idx on step_lists (user_id, updated_at);
drop trigger if exists step_lists_set_updated on step_lists;
create trigger step_lists_set_updated before update on step_lists for each row execute function set_updated_at();
alter table step_lists enable row level security;
drop policy if exists "step_lists_select_own" on step_lists;
create policy "step_lists_select_own" on step_lists for select to authenticated using (user_id = auth.uid());
drop policy if exists "step_lists_insert_own" on step_lists;
create policy "step_lists_insert_own" on step_lists for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "step_lists_update_own" on step_lists;
create policy "step_lists_update_own" on step_lists for update to authenticated using (user_id = auth.uid());
drop policy if exists "step_lists_delete_own" on step_lists;
create policy "step_lists_delete_own" on step_lists for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.step_lists to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'step_lists') then
    alter publication supabase_realtime add table step_lists;
  end if;
end $$;

create table if not exists step_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  list_id uuid references step_lists(id) on delete set null,
  step_id text not null,
  date date not null,
  state text not null default 'none'
);
create index if not exists step_logs_user_updated_idx on step_logs (user_id, updated_at);
drop trigger if exists step_logs_set_updated on step_logs;
create trigger step_logs_set_updated before update on step_logs for each row execute function set_updated_at();
alter table step_logs enable row level security;
drop policy if exists "step_logs_select_own" on step_logs;
create policy "step_logs_select_own" on step_logs for select to authenticated using (user_id = auth.uid());
drop policy if exists "step_logs_insert_own" on step_logs;
create policy "step_logs_insert_own" on step_logs for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "step_logs_update_own" on step_logs;
create policy "step_logs_update_own" on step_logs for update to authenticated using (user_id = auth.uid());
drop policy if exists "step_logs_delete_own" on step_logs;
create policy "step_logs_delete_own" on step_logs for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.step_logs to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'step_logs') then
    alter publication supabase_realtime add table step_logs;
  end if;
end $$;

alter table step_lists drop constraint if exists step_lists_values_check;
alter table step_lists add constraint step_lists_values_check check (
  char_length(title) between 1 and 80
  and start_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' and days_mask between 1 and 127
  and jsonb_typeof(steps) = 'object' and coalesce(jsonb_typeof(steps -> 'items') = 'array', false));
alter table step_logs drop constraint if exists step_logs_values_check;
alter table step_logs add constraint step_logs_values_check check (
  char_length(step_id) between 1 and 64 and state in ('done', 'skipped', 'none'));
create index if not exists step_logs_list_date_idx on step_logs (list_id, date);

drop trigger if exists step_logs_same_owner on step_logs;
create trigger step_logs_same_owner before insert or update of user_id, list_id
  on step_logs for each row execute function enforce_same_owner('list_id','step_lists');
