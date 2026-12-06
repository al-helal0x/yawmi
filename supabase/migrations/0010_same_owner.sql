-- GENERATED from build/spec.py + build/static/0010_same_owner.sql. DO NOT EDIT. Owner: Manager.
create or replace function enforce_same_owner() returns trigger
language plpgsql security definer set search_path = public as $$
declare i int; col text; ref_table text; ref_id uuid; owner uuid;
begin
  for i in 0 .. TG_NARGS / 2 - 1 loop
    col := TG_ARGV[2 * i];
    ref_table := TG_ARGV[2 * i + 1];
    ref_id := nullif(to_jsonb(NEW) ->> col, '')::uuid;
    continue when ref_id is null;
    owner := null;
    execute format('select user_id from public.%I where id = $1', ref_table) into owner using ref_id;
    if owner is not null and owner <> NEW.user_id then   -- user_id إلزامي، فـ null = الصف غير موجود (لا نعتمد FOUND: EXECUTE لا يضبطه)
      raise exception 'المرجع % يخص مستخدماً آخر', col using errcode = '23503';   -- foreign_key_violation
    end if;
  end loop;
  return NEW;
end $$;
revoke all on function enforce_same_owner() from public, anon, authenticated;

drop trigger if exists routines_same_owner on routines;
create trigger routines_same_owner before insert or update of user_id, place_id, from_place_id, to_place_id, companion_goal_id, anchor_routine_id
  on routines for each row execute function enforce_same_owner(
    'place_id','places', 'from_place_id','places', 'to_place_id','places', 'companion_goal_id','goals', 'anchor_routine_id','routines');

drop trigger if exists events_same_owner on events;
create trigger events_same_owner before insert or update of user_id, place_id, from_place_id, to_place_id, routine_id
  on events for each row execute function enforce_same_owner(
    'place_id','places', 'from_place_id','places', 'to_place_id','places', 'routine_id','routines');

drop trigger if exists trips_same_owner on trips;
create trigger trips_same_owner before insert or update of user_id, from_place_id, to_place_id
  on trips for each row execute function enforce_same_owner('from_place_id','places', 'to_place_id','places');

drop trigger if exists activities_same_owner on activities;
create trigger activities_same_owner before insert or update of user_id, goal_id, event_id
  on activities for each row execute function enforce_same_owner('goal_id','goals', 'event_id','events');
