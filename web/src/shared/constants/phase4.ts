// Phase 4 shared constants + pure helpers. Owner: Manager (contracts/phase4_prayer.md). Do not edit.
/** Minimum raw length of a free gap (minutes). One shared value: goals suggestions, reports ledger and engines import it (no local copies). */
export const MIN_GAP_MIN = 15;
export const PRAYERS = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const;
export type PrayerKey = (typeof PRAYERS)[number];
export type PrayerVenue = 'mosque_home' | 'mosque_campus' | 'mosque_travel' | 'home';
export interface VenueTimes { prep_min: number; walk_min: number; prayer_min: number; return_min: number }
export interface PrayerOverride { days: number[]; prayers: PrayerKey[]; venue: PrayerVenue }
export interface PrayerSettings {
  venues: Record<PrayerVenue, VenueTimes>;
  iqama_offset_min: Record<PrayerKey, number>;
  jumuah: VenueTimes & { iqama_offset_min: number };
  enabled: Record<PrayerKey, boolean>;
  venue_overrides: PrayerOverride[];
}

export const DEFAULT_PRAYER_SETTINGS: PrayerSettings = {
  venues: {
    mosque_home: { prep_min: 5, walk_min: 8, prayer_min: 12, return_min: 8 },
    mosque_campus: { prep_min: 4, walk_min: 6, prayer_min: 10, return_min: 6 },
    mosque_travel: { prep_min: 3, walk_min: 5, prayer_min: 10, return_min: 2 },
    home: { prep_min: 4, walk_min: 0, prayer_min: 10, return_min: 0 },
  },
  iqama_offset_min: { fajr: 20, dhuhr: 20, asr: 20, maghrib: 10, isha: 10 },
  jumuah: { prep_min: 10, walk_min: 8, prayer_min: 30, return_min: 8, iqama_offset_min: 15 },
  enabled: { fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true },
  venue_overrides: [],
};

/** Per-section merge of a stored `prayer_settings` object over the defaults (missing keys fall back). */
export function mergedPrayerSettings(stored: Partial<Record<keyof PrayerSettings, unknown>> | null | undefined): PrayerSettings {
  const s = (stored ?? {}) as Record<string, any>;
  const d = DEFAULT_PRAYER_SETTINGS;
  const venues = { ...d.venues } as Record<PrayerVenue, VenueTimes>;
  for (const k of Object.keys(s.venues ?? {}) as PrayerVenue[]) venues[k] = { ...(d.venues[k] ?? {}), ...s.venues[k] };
  return {
    venues,
    iqama_offset_min: { ...d.iqama_offset_min, ...(s.iqama_offset_min ?? {}) },
    jumuah: { ...d.jumuah, ...(s.jumuah ?? {}) },
    enabled: { ...d.enabled, ...(s.enabled ?? {}) },
    venue_overrides: Array.isArray(s.venue_overrides) ? s.venue_overrides : [],
  };
}

/** Venue for an ISO weekday and prayer: later overrides win, default `mosque_home`. */
export function venueFor(isoDow: number, prayer: PrayerKey, ps: PrayerSettings): PrayerVenue {
  let v: PrayerVenue = 'mosque_home';
  for (const o of ps.venue_overrides) if (o.days.includes(isoDow) && o.prayers.includes(prayer)) v = o.venue;
  return v;
}

/** Median of integers, rounded half UP (rule C). */
export function medianHalfUp(values: number[]): number {
  const v = [...values].sort((a, b) => a - b);
  const n = v.length;
  return n % 2 ? v[(n - 1) / 2] : Math.floor((v[n / 2 - 1] + v[n / 2] + 1) / 2);
}
