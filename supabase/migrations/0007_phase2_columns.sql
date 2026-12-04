-- GENERATED from build/spec.py (phase 2). DO NOT EDIT. Owner: Manager.
-- Additive only: every column is nullable or has a default. Safe to re-run.

alter table user_settings add column if not exists target_bedtime text;
alter table user_settings add column if not exists bedtime_tolerance_min integer not null default 30;
alter table user_settings add column if not exists target_wake_time text;
alter table user_settings add column if not exists wake_tolerance_min integer not null default 30;

alter table events add column if not exists anchor_prayer prayer_name;
alter table events add column if not exists anchor_offset_min integer not null default 0;

alter table ideas add column if not exists remind_prayer prayer_name;
alter table ideas add column if not exists remind_offset_min integer not null default 0;
alter table ideas add column if not exists remind_date date;

-- value checks
alter table user_settings drop constraint if exists user_settings_p2_check;
alter table user_settings add constraint user_settings_p2_check check (
  (target_bedtime is null or target_bedtime ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')
  and (target_wake_time is null or target_wake_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')
  and bedtime_tolerance_min between 5 and 180 and wake_tolerance_min between 5 and 180);
alter table events drop constraint if exists events_anchor_check;
alter table events add constraint events_anchor_check check (anchor_offset_min between -720 and 720);
alter table ideas drop constraint if exists ideas_remind_check;
alter table ideas add constraint ideas_remind_check check (remind_offset_min between -720 and 720);
