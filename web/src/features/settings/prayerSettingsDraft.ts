// OWNER: Member 2 — pure conversion and validation for the prayer settings form (contract §8.2).
// The draft is a full, private copy of PrayerSettings; every change returns a new object.
import {
  mergedPrayerSettings, PRAYERS, type PrayerKey, type PrayerOverride, type PrayerSettings, type PrayerVenue, type VenueTimes,
} from '@/shared/constants/phase4';
import { PRAYER_UI } from './strings.prayer';

export const VENUES: PrayerVenue[] = ['mosque_home', 'mosque_campus', 'mosque_travel', 'home'];
export const TIME_FIELDS: (keyof VenueTimes)[] = ['prep_min', 'walk_min', 'prayer_min', 'return_min'];
export interface Bounds { min: number; max: number }
export const BOUNDS = {
  prep_min: { min: 0, max: 60 }, walk_min: { min: 0, max: 60 }, prayer_min: { min: 1, max: 90 }, return_min: { min: 0, max: 60 },
  jumuah_prayer_min: { min: 1, max: 120 }, iqama_offset_min: { min: 0, max: 90 },
} satisfies Record<string, Bounds>;

/** A whole number inside the bounds; anything else keeps `previous` and returns the neutral hint. */
export function parseBounded(text: string, b: Bounds, previous: number): { value: number; hint: string | null } {
  const t = text.trim();
  const n = Number(t);
  if (/^\d+$/.test(t) && n >= b.min && n <= b.max) return { value: n, hint: null };
  return { value: previous, hint: PRAYER_UI.range(b.min, b.max) };
}

const copy = <T>(v: T): T => JSON.parse(JSON.stringify(v)) as T;

/** Stored object (or null) → form draft, with missing sections filled from the defaults. */
export const draftFromStored = (stored: Record<string, unknown> | null): PrayerSettings => copy(mergedPrayerSettings(stored));

/** Form draft → the whole object written to `user_settings.prayer_settings`. */
export const draftToStored = (d: PrayerSettings): Record<string, unknown> => copy(d) as unknown as Record<string, unknown>;

/** What the switch writes: on = the full defaults, off = null. */
export const switchValue = (on: boolean): Record<string, unknown> | null => (on ? draftToStored(draftFromStored(null)) : null);

export const setVenueTime = (d: PrayerSettings, v: PrayerVenue, f: keyof VenueTimes, n: number): PrayerSettings =>
  ({ ...d, venues: { ...d.venues, [v]: { ...d.venues[v], [f]: n } } });
export const setJumuah = (d: PrayerSettings, f: keyof PrayerSettings['jumuah'], n: number): PrayerSettings =>
  ({ ...d, jumuah: { ...d.jumuah, [f]: n } });
export const setIqama = (d: PrayerSettings, p: PrayerKey, n: number): PrayerSettings =>
  ({ ...d, iqama_offset_min: { ...d.iqama_offset_min, [p]: n } });
export const setEnabled = (d: PrayerSettings, p: PrayerKey, on: boolean): PrayerSettings =>
  ({ ...d, enabled: { ...d.enabled, [p]: on } });

export const addOverride = (d: PrayerSettings): PrayerSettings =>
  ({ ...d, venue_overrides: [...d.venue_overrides, { days: [], prayers: [], venue: 'mosque_campus' }] });
export const removeOverride = (d: PrayerSettings, i: number): PrayerSettings =>
  ({ ...d, venue_overrides: d.venue_overrides.filter((_, k) => k !== i) });
export const patchOverride = (d: PrayerSettings, i: number, p: Partial<PrayerOverride>): PrayerSettings =>
  ({ ...d, venue_overrides: d.venue_overrides.map((o, k) => (k === i ? { ...o, ...p } : o)) });

/** Adds/removes a day or prayer, keeping the canonical order. */
export const toggleDay = (days: number[], day: number): number[] =>
  (days.includes(day) ? days.filter((x) => x !== day) : [...days, day].sort((a, b) => a - b));
export const togglePrayer = (list: PrayerKey[], p: PrayerKey): PrayerKey[] => PRAYERS.filter((x) => (x === p ? !list.includes(p) : list.includes(x)));

export const overridesComplete = (d: PrayerSettings): boolean => d.venue_overrides.every((o) => o.days.length > 0 && o.prayers.length > 0);
