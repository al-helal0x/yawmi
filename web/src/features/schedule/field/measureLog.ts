// OWNER: Member 2 — the local measurement log of the web (contract phase4_field.md §5.2): localStorage only, never synced or exported by the server.
// Rule C (calibration) reads it later; this module only appends.
import { mergedPrayerSettings, venueFor, type PrayerKey, type PrayerVenue } from '@/shared/constants/phase4';
import { splitPrayer } from './fieldLogic';

export const MEASURE_KEY = 'yawmi.measurements.v1';
export const MEASURE_CAP = 500;
export type MeasureKind = 'walk' | 'prayer' | 'return';
export interface Measurement { kind: MeasureKind; minutes: number; venue: string; prayer: PrayerKey; at: string }
type StorageLike = Pick<Storage, 'getItem' | 'setItem'>;
const deviceStorage = (): StorageLike | null => { try { return typeof localStorage === 'undefined' ? null : localStorage; } catch { return null; } };

export function readMeasurements(storage: StorageLike | null = deviceStorage()): Measurement[] {
  try {
    const v = JSON.parse(storage?.getItem(MEASURE_KEY) ?? '[]') as unknown;
    return Array.isArray(v) ? (v as Measurement[]).filter((m) => m && typeof m.minutes === 'number') : [];
  } catch { return []; }
}

export function appendMeasurements(entries: Measurement[], storage: StorageLike | null = deviceStorage()): void {
  if (entries.length === 0 || !storage) return;
  try { storage.setItem(MEASURE_KEY, JSON.stringify([...readMeasurements(storage), ...entries].slice(-MEASURE_CAP))); } catch { /* the log is best-effort */ }
}

/**
 * The three values of one prayer trip: the time away (departure → back) split by the CURRENT minutes of the venue used (weights).
 * Nothing when the person skipped or prayed at home (no departure), or the total is not positive.
 */
export function prayerMeasurements(a: {
  prayer: PrayerKey; isoDow: number; departMin: number | null; doneMin: number; stored: Record<string, unknown> | null; at: Date;
}): Measurement[] {
  if (a.departMin === null) return [];
  const ps = mergedPrayerSettings(a.stored);
  const jumuah = a.prayer === 'dhuhr' && a.isoDow === 5;
  const venue: PrayerVenue | 'jumuah' = jumuah ? 'jumuah' : venueFor(a.isoDow, a.prayer, ps);
  const t = jumuah ? ps.jumuah : (ps.venues[venue as PrayerVenue] ?? ps.venues.mosque_home);
  const s = splitPrayer(a.departMin, a.doneMin, t.walk_min, t.prayer_min, t.return_min);
  if (!s) return [];
  const at = a.at.toISOString();
  return [
    { kind: 'walk', minutes: s.walk_min, venue, prayer: a.prayer, at },
    { kind: 'prayer', minutes: s.prayer_min, venue, prayer: a.prayer, at },
    { kind: 'return', minutes: s.return_min, venue, prayer: a.prayer, at },
  ];
}
