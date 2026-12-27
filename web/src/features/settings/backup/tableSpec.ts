// OWNER: Member 2 — column specs for the 13 synced tables, transcribed from contracts/schema.sql (+ 0007).
// Column DSL:  type + flag.   '!' = NOT NULL without a default (required)   '?' = nullable   '' = NOT NULL with a default.
//   types: uuid text int float bool ts date tags ints ayat json, or  e:<enum>   (ints = integer[] such as ideas.remind_before_min)
import { ActivityStatusValues, BlockKindValues, EndModeValues, EventStatusValues, GoalDomainValues, IdeaKindValues, IdeaSourceValues, IdeaStatusValues, PlaceKindValues, PrayerNameValues, SleepSourceValues, StartModeValues, ThemePrefValues, TripSourceValues } from '@/shared/types/enums';
import { TABLES, type TableName } from '@/shared/types/entities';

export const ENUMS: Record<string, readonly string[]> = {
  block_kind: BlockKindValues, start_mode: StartModeValues, end_mode: EndModeValues, prayer_name: PrayerNameValues, place_kind: PlaceKindValues,
  event_status: EventStatusValues, goal_domain: GoalDomainValues, activity_status: ActivityStatusValues, idea_kind: IdeaKindValues,
  idea_status: IdeaStatusValues, idea_source: IdeaSourceValues, trip_source: TripSourceValues, sleep_source: SleepSourceValues, theme_pref: ThemePrefValues,
  anchor_side: ['before', 'after'],
  prayer_venue: ['mosque_home', 'mosque_campus', 'mosque_travel'],
  goal_unit: ['minutes', 'pages', 'both'],
};

/** Columns every table has. `user_id` is deliberately absent: it is always stripped (the owner is the current user). */
const BASE: Record<string, string> = { id: 'uuid!', created_at: 'ts', updated_at: 'ts', deleted_at: 'ts?' };

const T: Record<TableName, Record<string, string>> = {
  user_settings: {
    display_name: 'text?', locale: 'text', timezone: 'text', city: 'text?', latitude: 'float?', longitude: 'float?', prayer_method: 'int', theme: 'e:theme_pref',
    week_start_day: 'int', bedtime_after_isha_min: 'int', safety_margin_pct: 'int', target_bedtime: 'text?', bedtime_tolerance_min: 'int', target_wake_time: 'text?', wake_tolerance_min: 'int',
    // Phase 3 (optional: an old file without them imports as before; the DB defaults apply)
    bedtime_prayer: 'e:prayer_name?', bedtime_offset_min: 'int', wake_prayer: 'e:prayer_name?', wake_offset_min: 'int', trip_margin_min: 'int',
    // Phase 4 (optional; null = generated prayer blocks are off)
    prayer_settings: 'json?',
    // Phase 4 round E (optional; the DB defaults apply when absent: field mode off, no skipped questions)
    field_mode: 'bool', field_state: 'json',
    // Round G (optional; null = Quran plan off)
    quran: 'json?',
  },
  places: { name: 'text!', kind: 'e:place_kind', latitude: 'float!', longitude: 'float!', radius_m: 'int', note: 'text?', prayer_venue: 'e:prayer_venue?' },
  goals: {
    title: 'text!', domain: 'e:goal_domain', weekly_target_min: 'int', color: 'text?', active: 'bool',
    // Phase 4 round E (optional): goals in pages
    unit: 'e:goal_unit', weekly_target_pages: 'int',
  },
  routines: {
    title: 'text!', kind: 'e:block_kind', day_of_week: 'int!', sort_order: 'int', start_mode: 'e:start_mode', start_time: 'text?', start_prayer: 'e:prayer_name?', start_offset_min: 'int',
    end_mode: 'e:end_mode', end_time: 'text?', end_prayer: 'e:prayer_name?', end_offset_min: 'int', duration_min: 'int?', place_id: 'uuid?', companion_goal_id: 'uuid?', color: 'text?', active: 'bool',
    // Phase 3 (all optional)
    days_mask: 'int?', day_overrides: 'json', from_place_id: 'uuid?', to_place_id: 'uuid?', margin_min: 'int?', learn: 'bool',
    // Phase 3b (optional; a SOFT link — no foreign key, a dangling anchor is just an orphan the engine hides): this routine is a trip leg of another routine
    anchor_routine_id: 'uuid?', anchor_side: 'e:anchor_side?',
  },
  events: {
    title: 'text!', kind: 'e:block_kind', starts_at: 'ts!', ends_at: 'ts!', status: 'e:event_status', place_id: 'uuid?', routine_id: 'uuid?', notes: 'text?', is_exception: 'bool',
    anchor_prayer: 'e:prayer_name?', anchor_offset_min: 'int',
    // Phase 3 (all optional)
    actual_start_at: 'ts?', actual_end_at: 'ts?', from_place_id: 'uuid?', to_place_id: 'uuid?',
  },
  trips: { from_place_id: 'uuid?', to_place_id: 'uuid?', started_at: 'ts!', ended_at: 'ts?', duration_min: 'int?', distance_m: 'int?', source: 'e:trip_source', notes: 'text?' },
  sleep_logs: { sleep_start: 'ts!', sleep_end: 'ts!', source: 'e:sleep_source', quality: 'int?', notes: 'text?' },
  activities: { goal_id: 'uuid?', title: 'text!', domain: 'e:goal_domain', started_at: 'ts!', duration_min: 'int', status: 'e:activity_status', event_id: 'uuid?', notes: 'text?',
    pages: 'int?',   // Phase 4 round E (optional)
  },
  journal_entries: { entry_date: 'date!', body: 'text', mood: 'int?', energy: 'int?', audio_path: 'text?' },
  ideas: {
    title: 'text!', body: 'text?', kind: 'e:idea_kind', status: 'e:idea_status', priority: 'int', tags: 'tags', source: 'e:idea_source', remind_at: 'ts?', link_url: 'text?', meta: 'json',
    pinned: 'bool', remind_prayer: 'e:prayer_name?', remind_offset_min: 'int', remind_date: 'date?',
    // Phase 4 round E (optional): reminders before the due moment (at most 5, 1..43200 minutes) and the batch name
    remind_before_min: 'ints', group_name: 'text?',
  },
  prayer_cache: { date: 'date!', latitude: 'float!', longitude: 'float!', method: 'int!', fajr: 'text!', sunrise: 'text!', dhuhr: 'text!', asr: 'text!', maghrib: 'text!', isha: 'text!' },
  quran_segments: { surah: 'int!', ayah_from: 'int!', ayah_to: 'int!', page: 'int!', halves: 'int', rating10: 'int!', memorized_on: 'date!', is_new: 'bool' },
  quran_tests: { segment_id: 'uuid?', tested_on: 'date!', at: 'ts!', errors: 'int?', start: 'text?', other: 'bool', error_ayat: 'ayat' },
  habits: { title: 'text!', color: 'text?', freq: 'text', days_mask: 'int', weekly_count: 'int', time_mode: 'text', prayer: 'e:prayer_name?', time_of_day: 'text?', measure: 'text', target: 'int', unit: 'text?', goal_id: 'uuid?', start_date: 'date!', sort_order: 'int', active: 'bool' },
  habit_logs: { habit_id: 'uuid?', date: 'date!', value: 'int' },
  step_lists: { title: 'text!', start_time: 'text!', days_mask: 'int', steps: 'json', start_date: 'date!', sort_order: 'int', active: 'bool' },
  step_logs: { list_id: 'uuid?', step_id: 'text!', date: 'date!', state: 'text' },
};

/** Foreign keys: column → referenced table (all `on delete set null`). */
export const FKS: Partial<Record<TableName, Record<string, TableName>>> = {
  routines: { place_id: 'places', companion_goal_id: 'goals', from_place_id: 'places', to_place_id: 'places' },
  events: { place_id: 'places', routine_id: 'routines', from_place_id: 'places', to_place_id: 'places' },
  trips: { from_place_id: 'places', to_place_id: 'places' },
  activities: { goal_id: 'goals', event_id: 'events' },
  quran_tests: { segment_id: 'quran_segments' },
  habits: { goal_id: 'goals' },
  habit_logs: { habit_id: 'habits' },
  step_logs: { list_id: 'step_lists' },
};

export interface ColSpec { name: string; type: string; enumValues?: readonly string[]; required: boolean; nullable: boolean }

function parse(name: string, dsl: string): ColSpec {
  const flag = /[!?]$/.test(dsl) ? dsl.slice(-1) : '';
  const type = flag ? dsl.slice(0, -1) : dsl;
  const isEnum = type.startsWith('e:');
  return { name, type: isEnum ? 'enum' : type, enumValues: isEnum ? ENUMS[type.slice(2)] : undefined, required: flag === '!', nullable: flag === '?' };
}

/** Importable tables, in FK-safe order (the order of TABLES). */
export const SYNC_TABLES: readonly TableName[] = TABLES;
export const SPECS: Record<TableName, ColSpec[]> = Object.fromEntries(
  TABLES.map((t) => [t, Object.entries({ ...BASE, ...T[t] }).map(([n, d]) => parse(n, d))]),
) as Record<TableName, ColSpec[]>;

/** Column names in export order (base first, then the table's own columns). `user_id` and `search` never appear. */
export const columnsOf = (t: TableName): string[] => SPECS[t].map((c) => c.name);

export const TABLE_LABEL_AR: Record<TableName, string> = {
  user_settings: 'الإعدادات', places: 'الأماكن', goals: 'الأهداف', routines: 'الروتين', events: 'الأحداث', trips: 'الرحلات',
  sleep_logs: 'سجلات النوم', activities: 'الأنشطة', journal_entries: 'اليوميات', ideas: 'الأفكار', prayer_cache: 'كاش أوقات الصلاة',
  quran_segments: 'مقاطع الحفظ', quran_tests: 'سجل التسميع',
  habits: 'العادات', habit_logs: 'سجل العادات', step_lists: 'قوائم الروتين', step_logs: 'سجل الخطوات',
};
