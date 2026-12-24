-- GENERATED from build/spec.py (phase 4, round E: field mode, goals in pages, task reminders). DO NOT EDIT. Owner: Manager.
-- Additive only; every column is defaulted or nullable. No new table (see contracts/phase4_field.md). Safe to re-run.

alter table user_settings add column if not exists field_mode boolean not null default false;
alter table user_settings add column if not exists field_state jsonb not null default '{}';
alter table goals add column if not exists unit text not null default 'minutes';
alter table goals add column if not exists weekly_target_pages integer not null default 0;
alter table activities add column if not exists pages integer;
alter table ideas add column if not exists remind_before_min integer[] not null default '{}';
alter table ideas add column if not exists group_name text;

alter table user_settings drop constraint if exists user_settings_field_state_check;
alter table user_settings add constraint user_settings_field_state_check check (jsonb_typeof(field_state) = 'object');
alter table goals drop constraint if exists goals_unit_check;
alter table goals add constraint goals_unit_check check (unit in ('minutes', 'pages', 'both'));
alter table goals drop constraint if exists goals_weekly_target_pages_check;
alter table goals add constraint goals_weekly_target_pages_check check (weekly_target_pages >= 0);
alter table activities drop constraint if exists activities_pages_check;
alter table activities add constraint activities_pages_check check (pages is null or pages >= 0);
alter table ideas drop constraint if exists ideas_remind_before_check;
alter table ideas add constraint ideas_remind_before_check check (
  cardinality(remind_before_min) <= 5 and array_position(remind_before_min, null) is null
  and 1 <= all(remind_before_min) and 43200 >= all(remind_before_min));
alter table ideas drop constraint if exists ideas_group_name_check;
alter table ideas add constraint ideas_group_name_check check (group_name is null or char_length(group_name) between 1 and 60);
