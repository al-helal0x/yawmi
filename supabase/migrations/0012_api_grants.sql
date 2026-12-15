-- GENERATED from build/spec.py (phase 4, API grants). DO NOT EDIT. Owner: Manager.
-- Only the signed-in role gets table privileges; anon gets nothing. Row Level Security stays the barrier. Safe to re-run.
grant usage on schema public to authenticated;
grant select, insert, update, delete on
  public.user_settings, public.places, public.goals, public.routines, public.events, public.trips, public.sleep_logs, public.activities, public.journal_entries, public.ideas, public.prayer_cache
to authenticated;
