// Member 3 — pure sleep maths (unit-tested in sleepStats.test.ts)
import type { SleepLog } from '@/shared/types/entities';
import { toISODate } from '@/shared/lib/time';

export const sleepMinutes = (l: Pick<SleepLog, 'sleep_start' | 'sleep_end'>): number =>
  Math.max(0, Math.round((new Date(l.sleep_end).getTime() - new Date(l.sleep_start).getTime()) / 60000));

/** bedtime as minutes since 12:00 noon (so 23:30 → 690 and 00:30 → 750: nights that cross midnight stay contiguous) */
export function bedtimeKey(iso: string): number {
  const d = new Date(iso);
  const m = d.getHours() * 60 + d.getMinutes();
  return (m - 720 + 1440) % 1440;
}

export function mean(xs: number[]): number { return xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : 0; }
export function stdDev(xs: number[]): number {
  if (xs.length < 2) return 0;
  const m = mean(xs);
  return Math.sqrt(mean(xs.map((x) => (x - m) ** 2)));
}

export interface SleepSummary { count: number; avgMin: number; bedtimeStdMin: number | null; regularity: 'great' | 'good' | 'fair' | 'poor' | null }

/** Regularity = standard deviation of bedtime: ≤30 min great, ≤60 good, ≤90 fair, else poor. Needs ≥ 2 logs. */
export function summarize(logs: SleepLog[]): SleepSummary {
  const live = logs.filter((l) => !l.deleted_at);
  const avgMin = Math.round(mean(live.map(sleepMinutes)));
  if (live.length < 2) return { count: live.length, avgMin, bedtimeStdMin: null, regularity: null };
  const sd = Math.round(stdDev(live.map((l) => bedtimeKey(l.sleep_start))));
  return { count: live.length, avgMin, bedtimeStdMin: sd, regularity: sd <= 30 ? 'great' : sd <= 60 ? 'good' : sd <= 90 ? 'fair' : 'poor' };
}

/** nightly durations for the chart: one point per wake-up date (summed when several logs end the same day), last `days` days with data */
export function nightly(logs: SleepLog[], days = 14): { date: string; hours: number }[] {
  const map = new Map<string, number>();
  for (const l of logs) {
    if (l.deleted_at) continue;
    const k = toISODate(new Date(l.sleep_end));
    map.set(k, (map.get(k) ?? 0) + sleepMinutes(l));
  }
  return [...map.entries()].sort((a, b) => a[0].localeCompare(b[0])).slice(-days).map(([date, m]) => ({ date, hours: Math.round((m / 60) * 10) / 10 }));
}
