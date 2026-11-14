// OWNER: Member 2 — pure draft/validation logic for settings & onboarding.
import type { UserSettings } from '@/shared/types/entities';
import { strings } from './strings';
import type { SettingsPatch } from './useSettings';

export interface SettingsDraft {
  display_name: string; city: string; latitude: string; longitude: string;
  prayer_method: number; timezone: string; week_start_day: number; bedtime_after_isha_min: string; safety_margin_pct: string;
}
export type SettingsErrors = Partial<Record<'latitude' | 'longitude' | 'location' | 'timezone' | 'bedtime_after_isha_min' | 'safety_margin_pct', string>>;

export function draftFromSettings(s: UserSettings, hasRow: boolean): SettingsDraft {
  return {
    display_name: s.display_name ?? '',
    city: s.city ?? '',
    // before the first save, location starts empty so the user must choose it (the Makkah default is only a Demo fallback)
    latitude: hasRow && s.latitude != null ? String(s.latitude) : '',
    longitude: hasRow && s.longitude != null ? String(s.longitude) : '',
    prayer_method: s.prayer_method, timezone: s.timezone, week_start_day: s.week_start_day,
    bedtime_after_isha_min: String(s.bedtime_after_isha_min), safety_margin_pct: String(s.safety_margin_pct),
  };
}

const num = (s: string) => (s.trim() === '' ? NaN : Number(s));
export function isValidTimezone(tz: string): boolean {
  try { new Intl.DateTimeFormat('en', { timeZone: tz }); return true; } catch { return false; }
}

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
  };
}

/** Download helper payload: `{ exported_at, tables }` → pretty JSON text + a dated file name. */
export function exportFile(payload: unknown, now = new Date()): { text: string; name: string } {
  const d = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  return { text: JSON.stringify(payload, null, 2), name: `yawmi-export-${d}.json` };
}
