// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.
// Field names are EXACTLY the Postgres column names (snake_case). Timestamps are ISO strings, dates 'YYYY-MM-DD', times 'HH:MM'.
import type { BlockKind, StartMode, EndMode, PrayerName, PlaceKind, EventStatus, GoalDomain, ActivityStatus, IdeaKind, IdeaStatus, IdeaSource, TripSource, SleepSource, ThemePref } from './enums';

export interface BaseRow { id: string; user_id: string; created_at: string; updated_at: string; deleted_at: string | null; }
export type NewRow<T extends BaseRow> = Partial<Pick<T, 'id'>> & Omit<T, keyof BaseRow>;

export interface UserSettings extends BaseRow {
  display_name: string | null;
  locale: string;
  timezone: string;
  city: string | null;
  latitude: number | null;
  longitude: number | null;
  prayer_method: number;
  theme: ThemePref;
  week_start_day: number;
  bedtime_after_isha_min: number;
  safety_margin_pct: number;
  target_bedtime?: string | null;
  bedtime_tolerance_min?: number;
  target_wake_time?: string | null;
  wake_tolerance_min?: number;
  bedtime_prayer: PrayerName | null;
  bedtime_offset_min: number;
  wake_prayer: PrayerName | null;
  wake_offset_min: number;
  trip_margin_min: number;
  prayer_settings: Record<string, unknown> | null;
  field_mode?: boolean;
  field_state?: Record<string, unknown>;
  quran?: Record<string, unknown> | null;
}

export interface Place extends BaseRow {
  name: string;
  kind: PlaceKind;
  latitude: number;
  longitude: number;
  radius_m: number;
  note: string | null;
  prayer_venue: string | null;
}

export interface Goal extends BaseRow {
  title: string;
  domain: GoalDomain;
  weekly_target_min: number;
  color: string | null;
  active: boolean;
  unit?: string;
  weekly_target_pages?: number;
}

export interface Routine extends BaseRow {
  title: string;
  kind: BlockKind;
  day_of_week: number;
  sort_order: number;
  start_mode: StartMode;
  start_time: string | null;
  start_prayer: PrayerName | null;
  start_offset_min: number;
  end_mode: EndMode;
  end_time: string | null;
  end_prayer: PrayerName | null;
  end_offset_min: number;
  duration_min: number | null;
  place_id: string | null;
  companion_goal_id: string | null;
  color: string | null;
  active: boolean;
  days_mask: number | null;
  day_overrides: Record<string, unknown>;
  from_place_id: string | null;
  to_place_id: string | null;
  margin_min: number | null;
  learn: boolean;
  anchor_routine_id: string | null;
  anchor_side: string | null;
}

export interface CalEvent extends BaseRow {
  title: string;
  kind: BlockKind;
  starts_at: string;
  ends_at: string;
  status: EventStatus;
  place_id: string | null;
  routine_id: string | null;
  notes: string | null;
  is_exception: boolean;
  anchor_prayer?: PrayerName | null;
  anchor_offset_min?: number;
  actual_start_at: string | null;
  actual_end_at: string | null;
  from_place_id: string | null;
  to_place_id: string | null;
}

export interface Trip extends BaseRow {
  from_place_id: string | null;
  to_place_id: string | null;
  started_at: string;
  ended_at: string | null;
  duration_min: number | null;
  distance_m: number | null;
  source: TripSource;
  notes: string | null;
}

export interface SleepLog extends BaseRow {
  sleep_start: string;
  sleep_end: string;
  source: SleepSource;
  quality: number | null;
  notes: string | null;
}

export interface Activity extends BaseRow {
  goal_id: string | null;
  title: string;
  domain: GoalDomain;
  started_at: string;
  duration_min: number;
  status: ActivityStatus;
  event_id: string | null;
  notes: string | null;
  pages?: number | null;
}

export interface JournalEntry extends BaseRow {
  entry_date: string;
  body: string;
  mood: number | null;
  energy: number | null;
  audio_path: string | null;
}

export interface Idea extends BaseRow {
  title: string;
  body: string | null;
  kind: IdeaKind;
  status: IdeaStatus;
  priority: number;
  tags: string[];
  source: IdeaSource;
  remind_at: string | null;
  link_url: string | null;
  meta: Record<string, unknown>;
  pinned: boolean;
  remind_prayer?: PrayerName | null;
  remind_offset_min?: number;
  remind_date?: string | null;
  remind_before_min?: number[];
  group_name?: string | null;
}

export interface PrayerDay extends BaseRow {
  date: string;
  latitude: number;
  longitude: number;
  method: number;
  fajr: string;
  sunrise: string;
  dhuhr: string;
  asr: string;
  maghrib: string;
  isha: string;
}

export interface QuranSegmentRow extends BaseRow {
  surah: number;
  ayah_from: number;
  ayah_to: number;
  page: number;
  halves: number;
  rating10: number;
  memorized_on: string;
  is_new: boolean;
}

export interface QuranTestRow extends BaseRow {
  segment_id: string | null;
  tested_on: string;
  at: string;
  errors: number | null;
  start: string | null;
  other: boolean;
  error_ayat: number[];
}

export interface Habit extends BaseRow {
  title: string;
  color: string | null;
  freq: string;
  days_mask: number;
  weekly_count: number;
  time_mode: string;
  prayer: PrayerName | null;
  time_of_day: string | null;
  measure: string;
  target: number;
  unit: string | null;
  goal_id: string | null;
  start_date: string;
  sort_order: number;
  active: boolean;
}

export interface HabitLog extends BaseRow {
  habit_id: string | null;
  date: string;
  value: number;
}

export interface StepList extends BaseRow {
  title: string;
  start_time: string;
  days_mask: number;
  steps: Record<string, unknown>;
  start_date: string;
  sort_order: number;
  active: boolean;
}

export interface StepLog extends BaseRow {
  list_id: string | null;
  step_id: string;
  date: string;
  state: string;
}

export type TableName = 'user_settings' | 'places' | 'goals' | 'routines' | 'events' | 'trips' | 'sleep_logs' | 'activities' | 'journal_entries' | 'ideas' | 'prayer_cache' | 'quran_segments' | 'quran_tests' | 'habits' | 'habit_logs' | 'step_lists' | 'step_logs';
export const TABLES: TableName[] = ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache', 'quran_segments', 'quran_tests', 'habits', 'habit_logs', 'step_lists', 'step_logs'];
export interface TableMap { user_settings: UserSettings; places: Place; goals: Goal; routines: Routine; events: CalEvent; trips: Trip; sleep_logs: SleepLog; activities: Activity; journal_entries: JournalEntry; ideas: Idea; prayer_cache: PrayerDay; quran_segments: QuranSegmentRow; quran_tests: QuranTestRow; habits: Habit; habit_logs: HabitLog; step_lists: StepList; step_logs: StepLog; }
