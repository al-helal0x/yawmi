// OWNER: Member 2 — pure draft/validation logic for settings & onboarding.
import type { UserSettings } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { DEFAULT_TRIP_MARGIN_MIN } from '@/shared/constants/phase3';
import { DEFAULT_BEDTIME_TOLERANCE_MIN, DEFAULT_WAKE_TOLERANCE_MIN } from '@/shared/constants/phase2';
import { strings } from './strings';
import type { SettingsPatch } from './useSettings';

export interface SettingsDraft {
  display_name: string; city: string; latitude: string; longitude: string;
  prayer_method: number; timezone: string; week_start_day: number; bedtime_after_isha_min: string; safety_margin_pct: string;
  /** Sleep goals ('' = not set). Times are HH:MM, tolerances 5–180 minutes (the DB enforces the same). */
  target_bedtime: string; bedtime_tolerance_min: string; target_wake_time: string; wake_tolerance_min: string;
  /** Phase 3 rule S (contract §6): bedtime / wake is fixed (the HH:MM above) or anchored = prayer time of the day + offset (before/after). */
  bedtime_anchored: boolean; bedtime_prayer: PrayerName; bedtime_dir: 'before' | 'after'; bedtime_offset: string;
  wake_anchored: boolean; wake_prayer: PrayerName; wake_dir: 'before' | 'after'; wake_offset: string;
  /** Phase 3 rule M: default buffer before and after every trip, minutes (routines can override it). */
  trip_margin_min: string;
}
export type SettingsErrors = Partial<Record<'latitude' | 'longitude' | 'location' | 'timezone' | 'bedtime_after_isha_min' | 'safety_margin_pct' | 'target_bedtime' | 'bedtime_tolerance_min' | 'target_wake_time' | 'wake_tolerance_min' | 'bedtime_offset' | 'wake_offset' | 'trip_margin_min', string>>;

/** DB checks (0008): offsets within ±720 minutes, trip margin 0..60. */
export const SLEEP_OFFSET_MAX_MIN = 720;
export const TRIP_MARGIN_MAX_MIN = 60;

export function draftFromSettings(s: UserSettings, hasRow: boolean): SettingsDraft {
  return {
    display_name: s.display_name ?? '',
    city: s.city ?? '',
    // before the first save, location starts empty so the user must choose it (the Makkah default is only a Demo fallback)
    latitude: hasRow && s.latitude != null ? String(s.latitude) : '',
    longitude: hasRow && s.longitude != null ? String(s.longitude) : '',
    prayer_method: s.prayer_method, timezone: s.timezone, week_start_day: s.week_start_day,
    bedtime_after_isha_min: String(s.bedtime_after_isha_min), safety_margin_pct: String(s.safety_margin_pct),
    target_bedtime: s.target_bedtime ?? '', bedtime_tolerance_min: String(s.bedtime_tolerance_min ?? DEFAULT_BEDTIME_TOLERANCE_MIN),
    target_wake_time: s.target_wake_time ?? '', wake_tolerance_min: String(s.wake_tolerance_min ?? DEFAULT_WAKE_TOLERANCE_MIN),
    bedtime_anchored: !!s.bedtime_prayer, bedtime_prayer: s.bedtime_prayer ?? 'isha',
    bedtime_dir: (s.bedtime_offset_min ?? 0) < 0 ? 'before' : 'after', bedtime_offset: String(Math.abs(s.bedtime_offset_min ?? 0)),
    wake_anchored: !!s.wake_prayer, wake_prayer: s.wake_prayer ?? 'fajr',
    wake_dir: (s.wake_offset_min ?? 0) < 0 ? 'before' : 'after', wake_offset: String(Math.abs(s.wake_offset_min ?? 0)),
    trip_margin_min: String(s.trip_margin_min ?? DEFAULT_TRIP_MARGIN_MIN),
  };
}

const num = (s: string) => (s.trim() === '' ? NaN : Number(s));
export function isValidTimezone(tz: string): boolean {
  try { new Intl.DateTimeFormat('en', { timeZone: tz }); return true; } catch { return false; }
}

const HHMM = /^([01]?\d|2[0-3]):[0-5]\d$/;
/** '7:05' → '07:05' (the database only accepts two-digit hours). */
export const normalizeHHMM = (t: string) => t.trim().padStart(5, '0');
export const isValidHHMM = (t: string) => HHMM.test(t.trim());
const isIntIn = (s: string, lo: number, hi: number) => /^\d+$/.test(s.trim()) && Number(s) >= lo && Number(s) <= hi;
const isOffset = (s: string) => isIntIn(s, 0, SLEEP_OFFSET_MAX_MIN);
const signedOffset = (dir: 'before' | 'after', v: string) => (dir === 'before' ? -1 : 1) * Number(v);
const isTolerance = (s: string) => /^\d+$/.test(s.trim()) && Number(s) >= 5 && Number(s) <= 180;

export function validateSettings(d: SettingsDraft, opts: { requireLocation: boolean }): SettingsErrors {
  const V = strings.validation;
  const e: SettingsErrors = {};
  const hasLat = d.latitude.trim() !== '', hasLng = d.longitude.trim() !== '';
  if (opts.requireLocation && (!hasLat || !hasLng)) e.location = V.locationRequired;
  if (hasLat) { const n = num(d.latitude); if (!Number.isFinite(n) || n < -90 || n > 90) e.latitude = V.latitude; }
  if (hasLng) { const n = num(d.longitude); if (!Number.isFinite(n) || n < -180 || n > 180) e.longitude = V.longitude; }
  if (hasLat !== hasLng && !e.location) e.location = V.locationRequired;
  if (!d.timezone.trim() || !isValidTimezone(d.timezone.trim())) e.timezone = V.timezone;
  const b = num(d.bedtime_after_isha_min);
  if (!Number.isInteger(b) || b < 0 || b > 300) e.bedtime_after_isha_min = V.bedtime;
  const m = num(d.safety_margin_pct);
  if (!Number.isInteger(m) || m < 0 || m > 90) e.safety_margin_pct = V.safety;
  // A fixed time is only checked while it is the active mode (an anchored target keeps the stored fixed time untouched).
  if (!d.bedtime_anchored && d.target_bedtime.trim() !== '' && !isValidHHMM(d.target_bedtime)) e.target_bedtime = V.time;
  if (!d.wake_anchored && d.target_wake_time.trim() !== '' && !isValidHHMM(d.target_wake_time)) e.target_wake_time = V.time;
  if (d.bedtime_anchored && !isOffset(d.bedtime_offset)) e.bedtime_offset = V.sleepOffset;
  if (d.wake_anchored && !isOffset(d.wake_offset)) e.wake_offset = V.sleepOffset;
  if (!isIntIn(d.trip_margin_min, 0, TRIP_MARGIN_MAX_MIN)) e.trip_margin_min = V.tripMargin;
  if (!isTolerance(d.bedtime_tolerance_min)) e.bedtime_tolerance_min = V.tolerance;
  if (!isTolerance(d.wake_tolerance_min)) e.wake_tolerance_min = V.tolerance;
  return e;
}

export function draftToPatch(d: SettingsDraft): SettingsPatch {
  const hasLoc = d.latitude.trim() !== '' && d.longitude.trim() !== '';
  return {
    display_name: d.display_name.trim() || null,
    city: d.city.trim() || null,
    latitude: hasLoc ? Number(d.latitude) : null,
    longitude: hasLoc ? Number(d.longitude) : null,
    prayer_method: d.prayer_method,
    timezone: d.timezone.trim(),
    week_start_day: d.week_start_day,
    bedtime_after_isha_min: Number(d.bedtime_after_isha_min),
    safety_margin_pct: Number(d.safety_margin_pct),
    target_bedtime: d.target_bedtime.trim() ? normalizeHHMM(d.target_bedtime) : null,
    bedtime_tolerance_min: Number(d.bedtime_tolerance_min),
    target_wake_time: d.target_wake_time.trim() ? normalizeHHMM(d.target_wake_time) : null,
    wake_tolerance_min: Number(d.wake_tolerance_min),
    // Anchored: prayer + signed offset. Fixed: prayer null (the fixed target_* above applies) and offset 0.
    bedtime_prayer: d.bedtime_anchored ? d.bedtime_prayer : null,
    bedtime_offset_min: d.bedtime_anchored ? signedOffset(d.bedtime_dir, d.bedtime_offset) : 0,
    wake_prayer: d.wake_anchored ? d.wake_prayer : null,
    wake_offset_min: d.wake_anchored ? signedOffset(d.wake_dir, d.wake_offset) : 0,
    trip_margin_min: Number(d.trip_margin_min),
  };
}

/** Download helper payload: `{ exported_at, tables }` → pretty JSON text + a dated file name. */
export function exportFile(payload: unknown, now = new Date()): { text: string; name: string } {
  const d = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  return { text: JSON.stringify(payload, null, 2), name: `yawmi-export-${d}.json` };
}
