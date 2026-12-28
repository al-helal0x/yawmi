-- Round R (contracts/sync_v2.md): a stale write is refused instead of silently replacing a newer one.
-- rev      : server-owned version of the row, +1 on every change. Clients read it, never decide it.
-- base_rev : write-only. A v2 client sends the rev it edited; a v1 client never sends it and behaves as before.
-- write_id : id of the client's write, so that resending after a lost answer is not a conflict.
-- Safe to run again. prayer_cache is a cache and is left alone.

create or replace function public.rev_on_insert() returns trigger language plpgsql as $$
declare present boolean;
begin
  -- BEFORE INSERT also runs for an upsert of an existing row, and its changes show in EXCLUDED:
  -- touch nothing in that case.
  execute format('select exists(select 1 from %s where id = $1)', tg_relid::regclass) into present using new.id;
  if not present then
    new.rev := 1;
    new.base_rev := null;
  end if;
  return new;
end $$;

create or replace function public.rev_on_update() returns trigger language plpgsql as $$
begin
  if new.base_rev is not null then
    if new.write_id is not null and new.write_id = old.write_id then
      return old;  -- this very write is already stored
    end if;
    if new.base_rev <> old.rev then
      raise exception 'sync_conflict' using errcode = 'PT409',
        detail = format('row %s is at rev %s, the write was made on rev %s', old.id, old.rev, new.base_rev);
    end if;
  end if;
  new.rev := old.rev + 1;
  new.base_rev := null;
  return new;
end $$;

do $$
declare t text;
begin
  foreach t in array array['user_settings','places','goals','routines','events','trips','sleep_logs','activities',
                           'journal_entries','ideas','quran_segments','quran_tests','habits','habit_logs',
                           'step_lists','step_logs'] loop
    if to_regclass('public.' || t) is null then
      raise exception 'table % is missing: apply the earlier migrations first', t;
    end if;
    execute format('alter table public.%I add column if not exists rev bigint not null default 1', t);
    execute format('alter table public.%I add column if not exists base_rev bigint', t);
    execute format('alter table public.%I add column if not exists write_id uuid', t);
    execute format('drop trigger if exists rev_insert on public.%I', t);
    execute format('create trigger rev_insert before insert on public.%I for each row execute function public.rev_on_insert()', t);
    -- "zz": runs after the updated_at trigger, so a repeated write leaves updated_at as it was
    execute format('drop trigger if exists zz_rev_update on public.%I', t);
    execute format('create trigger zz_rev_update before update on public.%I for each row execute function public.rev_on_update()', t);
  end loop;
end $$;
