-- GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager. (REFERENCE: full schema = 0001 + 0007 + 0008; apply migrations, not this file)
create extension if not exists pgcrypto;

create type block_kind as enum ('university', 'course', 'commute', 'prayer', 'sleep', 'free', 'work', 'other');
create type start_mode as enum ('fixed', 'prayer_relative', 'after_previous');
create type end_mode as enum ('fixed', 'prayer_relative', 'duration');
create type prayer_name as enum ('fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha');
create type place_kind as enum ('home', 'university', 'institute', 'work', 'other');
create type event_status as enum ('planned', 'done', 'skipped');
create type goal_domain as enum ('reading', 'skill', 'quran', 'study', 'course', 'other');
create type activity_status as enum ('planned', 'done', 'postponed');
create type idea_kind as enum ('project', 'book', 'plan', 'skill', 'task', 'other');
create type idea_status as enum ('inbox', 'active', 'done', 'archived');
create type idea_source as enum ('typed', 'voice', 'share');
create type trip_source as enum ('auto', 'manual');
create type sleep_source as enum ('watch', 'manual');
create type theme_pref as enum ('light', 'dark', 'system');

create or replace function set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

create table user_settings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  display_name text,
  locale text not null default 'ar',
  timezone text not null default 'UTC',
  city text,
  latitude double precision,
  longitude double precision,
  prayer_method integer not null default 3,
  theme theme_pref not null default 'system',
  week_start_day integer not null default 6,
  bedtime_after_isha_min integer not null default 90,
  safety_margin_pct integer not null default 10,
  target_bedtime text,
  bedtime_tolerance_min integer not null default 30,
  target_wake_time text,
  wake_tolerance_min integer not null default 30,
  bedtime_prayer prayer_name,
  bedtime_offset_min integer not null default 0,
  wake_prayer prayer_name,
  wake_offset_min integer not null default 0,
  trip_margin_min integer not null default 15,
  prayer_settings jsonb,
  field_mode boolean not null default false,
  field_state jsonb not null default '{}',
  quran jsonb,
  unique (user_id)
);
create index user_settings_user_updated_idx on user_settings (user_id, updated_at);
create trigger user_settings_set_updated before update on user_settings for each row execute function set_updated_at();
alter table user_settings enable row level security;
create policy "user_settings_select_own" on user_settings for select to authenticated using (user_id = auth.uid());
create policy "user_settings_insert_own" on user_settings for insert to authenticated with check (user_id = auth.uid());
create policy "user_settings_update_own" on user_settings for update to authenticated using (user_id = auth.uid());
create policy "user_settings_delete_own" on user_settings for delete to authenticated using (user_id = auth.uid());

create table places (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  name text not null,
  kind place_kind not null default 'other',
  latitude double precision not null,
  longitude double precision not null,
  radius_m integer not null default 150,
  note text,
  prayer_venue text
);
create index places_user_updated_idx on places (user_id, updated_at);
create trigger places_set_updated before update on places for each row execute function set_updated_at();
alter table places enable row level security;
create policy "places_select_own" on places for select to authenticated using (user_id = auth.uid());
create policy "places_insert_own" on places for insert to authenticated with check (user_id = auth.uid());
create policy "places_update_own" on places for update to authenticated using (user_id = auth.uid());
create policy "places_delete_own" on places for delete to authenticated using (user_id = auth.uid());

create table goals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  domain goal_domain not null default 'other',
  weekly_target_min integer not null default 0,
  color text,
  active boolean not null default true,
  unit text not null default 'minutes',
  weekly_target_pages integer not null default 0
);
create index goals_user_updated_idx on goals (user_id, updated_at);
create trigger goals_set_updated before update on goals for each row execute function set_updated_at();
alter table goals enable row level security;
create policy "goals_select_own" on goals for select to authenticated using (user_id = auth.uid());
create policy "goals_insert_own" on goals for insert to authenticated with check (user_id = auth.uid());
create policy "goals_update_own" on goals for update to authenticated using (user_id = auth.uid());
create policy "goals_delete_own" on goals for delete to authenticated using (user_id = auth.uid());

create table routines (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  kind block_kind not null default 'other',
  day_of_week integer not null,
  sort_order integer not null default 0,
  start_mode start_mode not null default 'fixed',
  start_time text,
  start_prayer prayer_name,
  start_offset_min integer not null default 0,
  end_mode end_mode not null default 'fixed',
  end_time text,
  end_prayer prayer_name,
  end_offset_min integer not null default 0,
  duration_min integer,
  place_id uuid references places(id) on delete set null,
  companion_goal_id uuid references goals(id) on delete set null,
  color text,
  active boolean not null default true,
  days_mask integer,
  day_overrides jsonb not null default '{}',
  from_place_id uuid references places(id) on delete set null,
  to_place_id uuid references places(id) on delete set null,
  margin_min integer,
  learn boolean not null default true,
  anchor_routine_id uuid,
  anchor_side text
);
create index routines_user_updated_idx on routines (user_id, updated_at);
create trigger routines_set_updated before update on routines for each row execute function set_updated_at();
alter table routines enable row level security;
create policy "routines_select_own" on routines for select to authenticated using (user_id = auth.uid());
create policy "routines_insert_own" on routines for insert to authenticated with check (user_id = auth.uid());
create policy "routines_update_own" on routines for update to authenticated using (user_id = auth.uid());
create policy "routines_delete_own" on routines for delete to authenticated using (user_id = auth.uid());

create table events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  kind block_kind not null default 'other',
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status event_status not null default 'planned',
  place_id uuid references places(id) on delete set null,
  routine_id uuid references routines(id) on delete set null,
  notes text,
  is_exception boolean not null default false,
  anchor_prayer prayer_name,
  anchor_offset_min integer not null default 0,
  actual_start_at timestamptz,
  actual_end_at timestamptz,
  from_place_id uuid references places(id) on delete set null,
  to_place_id uuid references places(id) on delete set null
);
create index events_user_updated_idx on events (user_id, updated_at);
create trigger events_set_updated before update on events for each row execute function set_updated_at();
alter table events enable row level security;
create policy "events_select_own" on events for select to authenticated using (user_id = auth.uid());
create policy "events_insert_own" on events for insert to authenticated with check (user_id = auth.uid());
create policy "events_update_own" on events for update to authenticated using (user_id = auth.uid());
create policy "events_delete_own" on events for delete to authenticated using (user_id = auth.uid());

create table trips (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  from_place_id uuid references places(id) on delete set null,
  to_place_id uuid references places(id) on delete set null,
  started_at timestamptz not null,
  ended_at timestamptz,
  duration_min integer,
  distance_m integer,
  source trip_source not null default 'manual',
  notes text
);
create index trips_user_updated_idx on trips (user_id, updated_at);
create trigger trips_set_updated before update on trips for each row execute function set_updated_at();
alter table trips enable row level security;
create policy "trips_select_own" on trips for select to authenticated using (user_id = auth.uid());
create policy "trips_insert_own" on trips for insert to authenticated with check (user_id = auth.uid());
create policy "trips_update_own" on trips for update to authenticated using (user_id = auth.uid());
create policy "trips_delete_own" on trips for delete to authenticated using (user_id = auth.uid());

create table sleep_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  sleep_start timestamptz not null,
  sleep_end timestamptz not null,
  source sleep_source not null default 'manual',
  quality integer,
  notes text
);
create index sleep_logs_user_updated_idx on sleep_logs (user_id, updated_at);
create trigger sleep_logs_set_updated before update on sleep_logs for each row execute function set_updated_at();
alter table sleep_logs enable row level security;
create policy "sleep_logs_select_own" on sleep_logs for select to authenticated using (user_id = auth.uid());
create policy "sleep_logs_insert_own" on sleep_logs for insert to authenticated with check (user_id = auth.uid());
create policy "sleep_logs_update_own" on sleep_logs for update to authenticated using (user_id = auth.uid());
create policy "sleep_logs_delete_own" on sleep_logs for delete to authenticated using (user_id = auth.uid());

create table activities (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  goal_id uuid references goals(id) on delete set null,
  title text not null,
  domain goal_domain not null default 'other',
  started_at timestamptz not null,
  duration_min integer not null default 0,
  status activity_status not null default 'done',
  event_id uuid references events(id) on delete set null,
  notes text,
  pages integer
);
create index activities_user_updated_idx on activities (user_id, updated_at);
create trigger activities_set_updated before update on activities for each row execute function set_updated_at();
alter table activities enable row level security;
create policy "activities_select_own" on activities for select to authenticated using (user_id = auth.uid());
create policy "activities_insert_own" on activities for insert to authenticated with check (user_id = auth.uid());
create policy "activities_update_own" on activities for update to authenticated using (user_id = auth.uid());
create policy "activities_delete_own" on activities for delete to authenticated using (user_id = auth.uid());

create table journal_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  entry_date date not null,
  body text not null default '',
  mood integer,
  energy integer,
  audio_path text
);
create index journal_entries_user_updated_idx on journal_entries (user_id, updated_at);
create trigger journal_entries_set_updated before update on journal_entries for each row execute function set_updated_at();
alter table journal_entries enable row level security;
create policy "journal_entries_select_own" on journal_entries for select to authenticated using (user_id = auth.uid());
create policy "journal_entries_insert_own" on journal_entries for insert to authenticated with check (user_id = auth.uid());
create policy "journal_entries_update_own" on journal_entries for update to authenticated using (user_id = auth.uid());
create policy "journal_entries_delete_own" on journal_entries for delete to authenticated using (user_id = auth.uid());

create table ideas (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  title text not null,
  body text,
  kind idea_kind not null default 'other',
  status idea_status not null default 'inbox',
  priority integer not null default 0,
  tags text[] not null default '{}',
  source idea_source not null default 'typed',
  remind_at timestamptz,
  link_url text,
  meta jsonb not null default '{}',
  pinned boolean not null default false,
  remind_prayer prayer_name,
  remind_offset_min integer not null default 0,
  remind_date date,
  remind_before_min integer[] not null default '{}',
  group_name text
);
create index ideas_user_updated_idx on ideas (user_id, updated_at);
create trigger ideas_set_updated before update on ideas for each row execute function set_updated_at();
alter table ideas enable row level security;
create policy "ideas_select_own" on ideas for select to authenticated using (user_id = auth.uid());
create policy "ideas_insert_own" on ideas for insert to authenticated with check (user_id = auth.uid());
create policy "ideas_update_own" on ideas for update to authenticated using (user_id = auth.uid());
create policy "ideas_delete_own" on ideas for delete to authenticated using (user_id = auth.uid());

create table prayer_cache (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  date date not null,
  latitude double precision not null,
  longitude double precision not null,
  method integer not null,
  fajr text not null,
  sunrise text not null,
  dhuhr text not null,
  asr text not null,
  maghrib text not null,
  isha text not null,
  unique (user_id, date, method)
);
create index prayer_cache_user_updated_idx on prayer_cache (user_id, updated_at);
create trigger prayer_cache_set_updated before update on prayer_cache for each row execute function set_updated_at();
alter table prayer_cache enable row level security;
create policy "prayer_cache_select_own" on prayer_cache for select to authenticated using (user_id = auth.uid());
create policy "prayer_cache_insert_own" on prayer_cache for insert to authenticated with check (user_id = auth.uid());
create policy "prayer_cache_update_own" on prayer_cache for update to authenticated using (user_id = auth.uid());
create policy "prayer_cache_delete_own" on prayer_cache for delete to authenticated using (user_id = auth.uid());

create table quran_segments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  surah integer not null,
  ayah_from integer not null,
  ayah_to integer not null,
  page integer not null,
  halves integer not null default 2,
  rating10 integer not null,
  memorized_on date not null,
  is_new boolean not null default false
);
create index quran_segments_user_updated_idx on quran_segments (user_id, updated_at);
create trigger quran_segments_set_updated before update on quran_segments for each row execute function set_updated_at();
alter table quran_segments enable row level security;
create policy "quran_segments_select_own" on quran_segments for select to authenticated using (user_id = auth.uid());
create policy "quran_segments_insert_own" on quran_segments for insert to authenticated with check (user_id = auth.uid());
create policy "quran_segments_update_own" on quran_segments for update to authenticated using (user_id = auth.uid());
create policy "quran_segments_delete_own" on quran_segments for delete to authenticated using (user_id = auth.uid());

create table quran_tests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  segment_id uuid references quran_segments(id) on delete set null,
  tested_on date not null,
  at timestamptz not null,
  errors integer,
  start text,
  other boolean not null default false,
  error_ayat integer[] not null default '{}'
);
create index quran_tests_user_updated_idx on quran_tests (user_id, updated_at);
create trigger quran_tests_set_updated before update on quran_tests for each row execute function set_updated_at();
alter table quran_tests enable row level security;
create policy "quran_tests_select_own" on quran_tests for select to authenticated using (user_id = auth.uid());
create policy "quran_tests_insert_own" on quran_tests for insert to authenticated with check (user_id = auth.uid());
create policy "quran_tests_update_own" on quran_tests for update to authenticated using (user_id = auth.uid());
create policy "quran_tests_delete_own" on quran_tests for delete to authenticated using (user_id = auth.uid());

create table habits (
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
create index habits_user_updated_idx on habits (user_id, updated_at);
create trigger habits_set_updated before update on habits for each row execute function set_updated_at();
alter table habits enable row level security;
create policy "habits_select_own" on habits for select to authenticated using (user_id = auth.uid());
create policy "habits_insert_own" on habits for insert to authenticated with check (user_id = auth.uid());
create policy "habits_update_own" on habits for update to authenticated using (user_id = auth.uid());
create policy "habits_delete_own" on habits for delete to authenticated using (user_id = auth.uid());

create table habit_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  habit_id uuid references habits(id) on delete set null,
  date date not null,
  value integer not null default 0
);
create index habit_logs_user_updated_idx on habit_logs (user_id, updated_at);
create trigger habit_logs_set_updated before update on habit_logs for each row execute function set_updated_at();
alter table habit_logs enable row level security;
create policy "habit_logs_select_own" on habit_logs for select to authenticated using (user_id = auth.uid());
create policy "habit_logs_insert_own" on habit_logs for insert to authenticated with check (user_id = auth.uid());
create policy "habit_logs_update_own" on habit_logs for update to authenticated using (user_id = auth.uid());
create policy "habit_logs_delete_own" on habit_logs for delete to authenticated using (user_id = auth.uid());

create table step_lists (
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
create index step_lists_user_updated_idx on step_lists (user_id, updated_at);
create trigger step_lists_set_updated before update on step_lists for each row execute function set_updated_at();
alter table step_lists enable row level security;
create policy "step_lists_select_own" on step_lists for select to authenticated using (user_id = auth.uid());
create policy "step_lists_insert_own" on step_lists for insert to authenticated with check (user_id = auth.uid());
create policy "step_lists_update_own" on step_lists for update to authenticated using (user_id = auth.uid());
create policy "step_lists_delete_own" on step_lists for delete to authenticated using (user_id = auth.uid());

create table step_logs (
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
create index step_logs_user_updated_idx on step_logs (user_id, updated_at);
create trigger step_logs_set_updated before update on step_logs for each row execute function set_updated_at();
alter table step_logs enable row level security;
create policy "step_logs_select_own" on step_logs for select to authenticated using (user_id = auth.uid());
create policy "step_logs_insert_own" on step_logs for insert to authenticated with check (user_id = auth.uid());
create policy "step_logs_update_own" on step_logs for update to authenticated using (user_id = auth.uid());
create policy "step_logs_delete_own" on step_logs for delete to authenticated using (user_id = auth.uid());

-- full-text search for the ideas inbox (used by rpc search_ideas, implemented by Member 1)
alter table ideas add column search tsvector generated always as (to_tsvector('simple', coalesce(title,'') || ' ' || coalesce(body,''))) stored;
create index ideas_search_idx on ideas using gin (search);
alter publication supabase_realtime add table user_settings, places, goals, routines, events, trips, sleep_logs, activities, journal_entries, ideas, prayer_cache, quran_segments, quran_tests, habits, habit_logs, step_lists, step_logs;
