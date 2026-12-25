-- GENERATED from build/spec.py (round G: Quran memorization storage). DO NOT EDIT. Owner: Manager.
-- Additive only. Safe to re-run.

alter table user_settings add column if not exists quran jsonb;
alter table user_settings drop constraint if exists user_settings_quran_check;
alter table user_settings add constraint user_settings_quran_check check (quran is null or jsonb_typeof(quran) = 'object');

create table if not exists quran_segments (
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
create index if not exists quran_segments_user_updated_idx on quran_segments (user_id, updated_at);
drop trigger if exists quran_segments_set_updated on quran_segments;
create trigger quran_segments_set_updated before update on quran_segments for each row execute function set_updated_at();
alter table quran_segments enable row level security;
drop policy if exists "quran_segments_select_own" on quran_segments;
create policy "quran_segments_select_own" on quran_segments for select to authenticated using (user_id = auth.uid());
drop policy if exists "quran_segments_insert_own" on quran_segments;
create policy "quran_segments_insert_own" on quran_segments for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "quran_segments_update_own" on quran_segments;
create policy "quran_segments_update_own" on quran_segments for update to authenticated using (user_id = auth.uid());
drop policy if exists "quran_segments_delete_own" on quran_segments;
create policy "quran_segments_delete_own" on quran_segments for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.quran_segments to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quran_segments') then
    alter publication supabase_realtime add table quran_segments;
  end if;
end $$;

create table if not exists quran_tests (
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
create index if not exists quran_tests_user_updated_idx on quran_tests (user_id, updated_at);
drop trigger if exists quran_tests_set_updated on quran_tests;
create trigger quran_tests_set_updated before update on quran_tests for each row execute function set_updated_at();
alter table quran_tests enable row level security;
drop policy if exists "quran_tests_select_own" on quran_tests;
create policy "quran_tests_select_own" on quran_tests for select to authenticated using (user_id = auth.uid());
drop policy if exists "quran_tests_insert_own" on quran_tests;
create policy "quran_tests_insert_own" on quran_tests for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "quran_tests_update_own" on quran_tests;
create policy "quran_tests_update_own" on quran_tests for update to authenticated using (user_id = auth.uid());
drop policy if exists "quran_tests_delete_own" on quran_tests;
create policy "quran_tests_delete_own" on quran_tests for delete to authenticated using (user_id = auth.uid());
grant select, insert, update, delete on public.quran_tests to authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'quran_tests') then
    alter publication supabase_realtime add table quran_tests;
  end if;
end $$;

alter table quran_segments drop constraint if exists quran_segments_range_check;
alter table quran_segments add constraint quran_segments_range_check check (
  surah between 1 and 114 and ayah_from >= 1 and ayah_to >= ayah_from and ayah_to <= 286
  and page between 1 and 604 and halves in (1, 2) and rating10 between 0 and 100);
alter table quran_tests drop constraint if exists quran_tests_result_check;
alter table quran_tests add constraint quran_tests_result_check check (
  (errors is not null or start is not null)
  and (errors is null or errors between 0 and 99)
  and (start is null or start in ('direct', 'cued', 'none'))
  and cardinality(error_ayat) <= 50 and array_position(error_ayat, null) is null);

drop trigger if exists quran_tests_same_owner on quran_tests;
create trigger quran_tests_same_owner before insert or update of user_id, segment_id
  on quran_tests for each row execute function enforce_same_owner('segment_id','quran_segments');
