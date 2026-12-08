-- GENERATED from build/spec.py (phase 4, prayer). DO NOT EDIT. Owner: Manager.
-- Additive only. prayer_settings / prayer_observations are jsonb OBJECTS (see contracts/phase4_prayer.md).

alter table user_settings add column if not exists prayer_settings jsonb not null default '{}';
alter table user_settings add column if not exists prayer_observations jsonb not null default '{}';
alter table places add column if not exists prayer_venue text;

alter table user_settings drop constraint if exists user_settings_prayer_check;
alter table user_settings add constraint user_settings_prayer_check check (
  jsonb_typeof(prayer_settings) = 'object' and jsonb_typeof(prayer_observations) = 'object');
alter table places drop constraint if exists places_prayer_venue_check;
alter table places add constraint places_prayer_venue_check check (
  prayer_venue is null or prayer_venue in ('mosque_home', 'mosque_campus', 'mosque_travel'));
