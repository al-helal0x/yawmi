// Member 3 (phase 2) — sleepAdherence per contracts/algorithms.md §4. Pure; twin of M5's sleep_adherence.dart.
import type { SleepLog, UserSettings } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { toISODate } from '@/shared/lib/time';
import { DEFAULT_BEDTIME_TOLERANCE_MIN, DEFAULT_WAKE_TOLERANCE_MIN, NAP_MAX_MINUTES } from '@/shared/constants/phase2';

export type AdherenceSettings = Pick<UserSettings, 'target_bedtime' | 'bedtime_tolerance_min' | 'target_wake_time' | 'wake_tolerance_min'>
  // Phase 3 Rule S: optional anchors (absent/null = fixed target, exactly the old behaviour)
  & Partial<Pick<UserSettings, 'bedtime_prayer' | 'bedtime_offset_min' | 'wake_prayer' | 'wake_offset_min'>>;
/** date 'YYYY-MM-DD' → prayer times 'HH:MM'. Only the dates of the nights being scored are needed. */
export type PrayerTimesByDate = Record<string, Partial<Record<PrayerName, string | null | undefined>> | undefined>;
export type AdherenceLog = Pick<SleepLog, 'sleep_start' | 'sleep_end'> & { deleted_at?: string | null };

export interface NightResult {
  night_date: string;       // 'YYYY-MM-DD'
  duration_min: number;
  sleep_start: string;      // as given (extra field, used by charts)
  sleep_end: string;
  /** present only when target_bedtime is set */
  bedtime_dev_min?: number; // + = late, − = early
  bedtime_met?: boolean;
  /** present only when target_wake_time is set */
  wake_dev_min?: number;
  wake_met?: boolean;
}

export interface Adherence {
  nights: NightResult[];
  tracked_nights: number;
  // bedtime summary — absent when target_bedtime is null (§4.7)
  bedtime_met_nights?: number;
  bedtime_rate_pct?: number;     // undefined while nothing is tracked
  avg_bedtime_dev_min?: number;
  bedtime_streak?: number;
  // wake summary — absent when target_wake_time is null
  wake_met_nights?: number;
}

const HHMM = /^(\d{1,2}):(\d{2})/;
function parseHHMM(v: string | null | undefined): { h: number; m: number } | null {
  if (!v) return null;
  const x = HHMM.exec(v);
  if (!x) return null;
  const h = Number(x[1]), m = Number(x[2]);
  return h <= 23 && m <= 59 ? { h, m } : null;
}
const minutesBetween = (a: Date, b: Date) => Math.round((b.getTime() - a.getTime()) / 60000);
const ymd = (iso: string) => iso.split('-').map(Number) as [number, number, number];
const dayBefore = (iso: string) => { const [y, m, d] = ymd(iso); return toISODate(new Date(y, m - 1, d - 1)); };

/** night_date: date of sleep_start when its hour ≥ 12, else the previous day. */
export function nightDateOf(sleepStart: Date): string {
  const d = new Date(sleepStart.getFullYear(), sleepStart.getMonth(), sleepStart.getDate() - (sleepStart.getHours() >= 12 ? 0 : 1));
  return toISODate(d);
}

/** Target bedtime instant for a night: on night_date if its hour ≥ 12, otherwise on the next calendar day. */
export function bedtimeTargetFor(nightDate: string, target: string): Date | null {
  const t = parseHHMM(target);
  if (!t) return null;
  const [y, m, d] = ymd(nightDate);
  return new Date(y, m - 1, d + (t.h >= 12 ? 0 : 1), t.h, t.m, 0, 0);
}

const addDays = (d: Date, n: number) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n, d.getHours(), d.getMinutes());
const atMinutes = (iso: string, min: number) => { const [y, m, d] = ymd(iso); return new Date(y, m - 1, d, 0, min, 0, 0); };

/** Rule S: a target is anchored when *_prayer is set; it is then (prayer time of that date + offset). */
export function hasBedtimeTarget(s: AdherenceSettings): boolean { return !!s.bedtime_prayer || !!parseHHMM(s.target_bedtime); }
export function hasWakeTarget(s: AdherenceSettings): boolean { return !!s.wake_prayer || !!parseHHMM(s.target_wake_time); }

/** Bedtime target of a night (belongs to night_date). Anchored → prayer(night_date)+offset; if that prayer time is unknown, falls back to the fixed target (or null). */
export function bedtimeTargetOf(nightDate: string, s: AdherenceSettings, prayers?: PrayerTimesByDate): Date | null {
  if (s.bedtime_prayer) {
    const p = parseHHMM(prayers?.[nightDate]?.[s.bedtime_prayer]);
    if (p) return atMinutes(nightDate, p.h * 60 + p.m + (s.bedtime_offset_min ?? 0));
  }
  return s.target_bedtime ? bedtimeTargetFor(nightDate, s.target_bedtime) : null;
}
/** Wake target (belongs to the calendar date of sleep_end). */
export function wakeTargetOf(endDate: string, s: AdherenceSettings, prayers?: PrayerTimesByDate): Date | null {
  if (s.wake_prayer) {
    const p = parseHHMM(prayers?.[endDate]?.[s.wake_prayer]);
    if (p) return atMinutes(endDate, p.h * 60 + p.m + (s.wake_offset_min ?? 0));
  }
  const w = parseHHMM(s.target_wake_time);
  return w ? atMinutes(endDate, w.h * 60 + w.m) : null;
}
/** Dates whose prayer times are needed to score the given logs (night dates and wake dates). */
export function prayerDatesNeeded(logs: AdherenceLog[]): string[] {
  const out = new Set<string>();
  for (const l of logs) {
    if (l.deleted_at) continue;
    const a = new Date(l.sleep_start), b = new Date(l.sleep_end);
    if (Number.isNaN(a.getTime()) || Number.isNaN(b.getTime())) continue;
    out.add(nightDateOf(a)); out.add(toISODate(b));
  }
  return [...out].sort();
}

/** Per-night results (steps 1–4). Sorted by night_date ascending. */
export function buildNights(settings: AdherenceSettings, logs: AdherenceLog[], prayers?: PrayerTimesByDate): NightResult[] {
  const bedTol = settings.bedtime_tolerance_min ?? DEFAULT_BEDTIME_TOLERANCE_MIN;
  const wakeTol = settings.wake_tolerance_min ?? DEFAULT_WAKE_TOLERANCE_MIN;

  const best = new Map<string, { start: Date; end: Date; dur: number; log: AdherenceLog }>();
  for (const l of logs) {
    if (l.deleted_at) continue;
    const start = new Date(l.sleep_start), end = new Date(l.sleep_end);
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) continue;
    const dur = minutesBetween(start, end);
    if (dur < NAP_MAX_MINUTES) continue;                                  // 1) naps
    const k = nightDateOf(start);                                          // 2) night attribution
    const cur = best.get(k);
    if (!cur || dur > cur.dur || (dur === cur.dur && start < cur.start)) best.set(k, { start, end, dur, log: l });
  }

  return [...best.entries()].sort((a, b) => a[0].localeCompare(b[0])).map(([night_date, v]) => {
    const n: NightResult = { night_date, duration_min: v.dur, sleep_start: v.log.sleep_start, sleep_end: v.log.sleep_end };
    const target = bedtimeTargetOf(night_date, settings, prayers);
    if (target) {
      n.bedtime_dev_min = minutesBetween(target, v.start);
      n.bedtime_met = Math.abs(n.bedtime_dev_min) <= bedTol;
    }
    const w = wakeTargetOf(toISODate(v.end), settings, prayers);
    if (w) {
      n.wake_dev_min = minutesBetween(w, v.end);
      n.wake_met = Math.abs(n.wake_dev_min) <= wakeTol;
    }
    return n;
  });
}

/** Summary (steps 5–7) over an already-built list of nights. */
export function summarizeNights(settings: AdherenceSettings, nights: NightResult[]): Adherence {
  const out: Adherence = { nights, tracked_nights: nights.length };
  if (hasBedtimeTarget(settings)) {
    const withBed = nights.filter((n) => n.bedtime_dev_min !== undefined);
    const met = withBed.filter((n) => n.bedtime_met).length;
    out.bedtime_met_nights = met;
    if (withBed.length) {
      out.bedtime_rate_pct = Math.round((100 * met) / withBed.length);            // .5 rounds up
      out.avg_bedtime_dev_min = Math.round(withBed.reduce((s, n) => s + (n.bedtime_dev_min as number), 0) / withBed.length);
    }
    // streak: consecutive CALENDAR nights that were met, ending at the last tracked night
    let streak = 0;
    for (let i = withBed.length - 1; i >= 0; i--) {
      const n = withBed[i];
      if (!n.bedtime_met) break;
      if (i < withBed.length - 1 && dayBefore(withBed[i + 1].night_date) !== n.night_date) break;
      streak++;
    }
    out.bedtime_streak = streak;
  }
  if (hasWakeTarget(settings)) out.wake_met_nights = nights.filter((n) => n.wake_met).length;
  return out;
}

export function sleepAdherence(settings: AdherenceSettings, logs: AdherenceLog[], prayers?: PrayerTimesByDate): Adherence {
  return summarizeNights(settings, buildNights(settings, logs, prayers));
}

/** Adherence restricted to nights whose night_date is within [fromISO, toISO] (used by the weekly dashboard). */
export function adherenceBetween(settings: AdherenceSettings, logs: AdherenceLog[], fromISO: string, toISO: string, prayers?: PrayerTimesByDate): Adherence {
  const nights = buildNights(settings, logs, prayers).filter((n) => n.night_date >= fromISO && n.night_date <= toISO);
  return summarizeNights(settings, nights);
}

/** Planned sleep length (minutes) when both targets exist; else null. */
export function targetSleepMinutes(settings: AdherenceSettings): number | null {
  const b = parseHHMM(settings.target_bedtime), w = parseHHMM(settings.target_wake_time);
  if (!b || !w) return null;
  return (((w.h * 60 + w.m) - (b.h * 60 + b.m)) % 1440 + 1440) % 1440;
}
