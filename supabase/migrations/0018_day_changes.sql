-- Adaptive day, stage 2 (contracts/day_changes.md): an append-only record of what changed in a day.
-- Needs 0017. Safe to run again.
create table if not exists day_changes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,                              -- unused: kept so the clients sync it like any table
  date date not null,                                  -- the day that changed
  recorded_at timestamptz not null default now(),      -- when the person pressed (device time, also offline)
  kind text not null check (kind in ('done','cancelled','happened')),
  target_type text check (target_type in ('routine','event')),
  target_id uuid,
  happening text,                                      -- «حدث شيء»: late, early, new_appointment, …
  minutes integer check (minutes between 0 and 1440),  -- null = not known yet
  note text,
  reverses_id uuid references day_changes(id) on delete cascade,   -- undo = a new row pointing here
  rev bigint not null default 1,
  base_rev bigint,
  write_id uuid,
  check ((target_type is null) = (target_id is null))
);
create index if not exists day_changes_user_date_idx on day_changes (user_id, date);
create index if not exists day_changes_user_updated_idx on day_changes (user_id, updated_at);

create or replace function public.day_changes_append_only() returns trigger language plpgsql as $$
begin
  if row(new.id, new.created_at, new.user_id, new.date, new.recorded_at, new.kind, new.target_type, new.target_id, new.happening, new.minutes, new.note, new.reverses_id, new.deleted_at)
     is distinct from
     row(old.id, old.created_at, old.user_id, old.date, old.recorded_at, old.kind, old.target_type, old.target_id, old.happening, old.minutes, old.note, old.reverses_id, old.deleted_at) then
    raise exception 'day_changes is append only';
  end if;
  return new;
end $$;
drop trigger if exists day_changes_append_only on day_changes;
create trigger day_changes_append_only before update on day_changes for each row execute function public.day_changes_append_only();
drop trigger if exists day_changes_set_updated on day_changes;
create trigger day_changes_set_updated before update on day_changes for each row execute function set_updated_at();
drop trigger if exists day_changes_same_owner on day_changes;
create trigger day_changes_same_owner before insert on day_changes for each row execute function enforce_same_owner('reverses_id','day_changes');
drop trigger if exists rev_insert on day_changes;
create trigger rev_insert before insert on day_changes for each row execute function public.rev_on_insert();
drop trigger if exists zz_rev_update on day_changes;
create trigger zz_rev_update before update on day_changes for each row execute function public.rev_on_update();

alter table day_changes enable row level security;
drop policy if exists "day_changes_select_own" on day_changes;
create policy "day_changes_select_own" on day_changes for select to authenticated using (user_id = auth.uid());
drop policy if exists "day_changes_insert_own" on day_changes;
create policy "day_changes_insert_own" on day_changes for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "day_changes_update_own" on day_changes;   -- for a resent write; the trigger refuses any change
create policy "day_changes_update_own" on day_changes for update to authenticated using (user_id = auth.uid());
revoke delete on public.day_changes from authenticated, anon;
grant select, insert, update on public.day_changes to authenticated;
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'day_changes') then
    alter publication supabase_realtime add table day_changes;
  end if;
end $$;
