-- GENERATED from build/spec.py (phase 3). DO NOT EDIT. Owner: Manager.
-- Additive only: every column is nullable or has a default. Safe to re-run.

alter table user_settings add column if not exists bedtime_prayer prayer_name;
alter table user_settings add column if not exists bedtime_offset_min integer not null default 0;
alter table user_settings add column if not exists wake_prayer prayer_name;
alter table user_settings add column if not exists wake_offset_min integer not null default 0;
alter table user_settings add column if not exists trip_margin_min integer not null default 15;

alter table routines add column if not exists days_mask integer;
alter table routines add column if not exists day_overrides jsonb not null default '{}';
alter table routines add column if not exists from_place_id uuid references places(id) on delete set null;
alter table routines add column if not exists to_place_id uuid references places(id) on delete set null;
alter table routines add column if not exists margin_min integer;
alter table routines add column if not exists learn boolean not null default true;

alter table events add column if not exists actual_start_at timestamptz;
alter table events add column if not exists actual_end_at timestamptz;
alter table events add column if not exists from_place_id uuid references places(id) on delete set null;
alter table events add column if not exists to_place_id uuid references places(id) on delete set null;

-- value checks
alter table user_settings drop constraint if exists user_settings_p3_check;
alter table user_settings add constraint user_settings_p3_check check (
  bedtime_offset_min between -720 and 720 and wake_offset_min between -720 and 720
  and trip_margin_min between 0 and 60);
alter table routines drop constraint if exists routines_p3_check;
alter table routines add constraint routines_p3_check check (
  (days_mask is null or days_mask between 0 and 127)
  and (margin_min is null or margin_min between 0 and 60)
  and jsonb_typeof(day_overrides) = 'object');
