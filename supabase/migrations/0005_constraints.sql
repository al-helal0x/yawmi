-- 0005_constraints: قيود تحقق إضافية. قابلة لإعادة التشغيل (تتخطى الموجود).
-- صيغة الوقت: HH:MM (24 ساعة).

do $do$
declare
  c record;
  hhmm constant text := '^([01][0-9]|2[0-3]):[0-5][0-9]$';
begin
  for c in
    select * from (values
      ('routines',      'routines_day_of_week_chk',   'day_of_week between 1 and 7'),
      ('sleep_logs',    'sleep_logs_quality_chk',     'quality is null or quality between 1 and 5'),
      ('journal_entries','journal_mood_chk',          'mood is null or mood between 1 and 5'),
      ('journal_entries','journal_energy_chk',        'energy is null or energy between 1 and 5'),
      ('routines',      'routines_start_time_chk',    format('start_time is null or start_time ~ %L', hhmm)),
      ('routines',      'routines_end_time_chk',      format('end_time is null or end_time ~ %L', hhmm)),
      ('prayer_cache',  'prayer_cache_times_chk',     format('fajr ~ %1$L and sunrise ~ %1$L and dhuhr ~ %1$L and asr ~ %1$L and maghrib ~ %1$L and isha ~ %1$L', hhmm)),
      ('places',        'places_radius_chk',          'radius_m > 0'),
      ('goals',         'goals_weekly_target_chk',    'weekly_target_min >= 0'),
      ('events',        'events_time_order_chk',      'ends_at > starts_at')
    ) as t(tbl, name, expr)
  loop
    if not exists (
      select 1 from pg_constraint
      where conname = c.name and conrelid = ('public.' || c.tbl)::regclass
    ) then
      execute format('alter table public.%I add constraint %I check (%s)', c.tbl, c.name, c.expr);
    end if;
  end loop;
end
$do$;
