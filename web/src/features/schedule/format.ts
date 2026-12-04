// OWNER: Member 2 — Arabic formatting helpers shared by schedule / prayer / settings.
// Digits are Western (0-9) everywhere, matching the HH:MM values in the contracts.
import type { Routine } from '@/shared/types/entities';
import { PrayerNameLabelAr, type PrayerName } from '@/shared/types/enums';
import { hhmmOn } from '@/shared/lib/time';

const unit = (n: number, one: string, two: string, few: string, many: string, genitive: boolean) => {
  if (n === 1) return one;
  if (n === 2) return genitive ? two.replace('ان', 'ين') : two;
  if (n >= 3 && n <= 10) return `${n} ${few}`;
  return `${n} ${many}`;
};

/** 80 → «ساعة و20 دقيقة»; 120 → «ساعتان». `genitive` gives «ساعتين» for use after «بعد» / «بـ». */
export function formatDuration(totalMin: number, opts: { genitive?: boolean } = {}): string {
  const g = !!opts.genitive;
  const t = Math.max(0, Math.round(totalMin));
  const h = Math.floor(t / 60);
  const m = t % 60;
  const parts: string[] = [];
  if (h > 0) parts.push(unit(h, 'ساعة', 'ساعتان', 'ساعات', 'ساعة', g));
  if (m > 0 || h === 0) parts.push(m === 0 ? '0 دقيقة' : unit(m, 'دقيقة', 'دقيقتان', 'دقائق', 'دقيقة', g));
  return parts.join(' و');
}

const pad = (n: number) => String(n).padStart(2, '0');
/** Date or ISO string → 'HH:MM' (24h, device-local). */
export function formatClock(v: Date | string): string {
  const d = typeof v === 'string' ? new Date(v) : v;
  return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** '2026-11-15' → «الأحد 15 نوفمبر 2026» */
export function formatDayLabel(dateISO: string, opts: { short?: boolean } = {}): string {
  const d = hhmmOn(dateISO, '12:00');
  return new Intl.DateTimeFormat('ar-u-nu-latn', opts.short
    ? { weekday: 'short', day: 'numeric', month: 'short' }
    : { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(d);
}

/** ISO day-of-week (1=Mon … 7=Sun) → Arabic weekday name. */
export const WEEKDAY_AR: Record<number, string> = { 1: 'الإثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة', 6: 'السبت', 7: 'الأحد' };

const offsetPhrase = (prayerLabel: string, offset: number) =>
  offset === 0 ? `عند ${prayerLabel}`
    : offset > 0 ? `بعد ${prayerLabel} بـ ${formatDuration(offset, { genitive: true })}`
      : `قبل ${prayerLabel} بـ ${formatDuration(-offset, { genitive: true })}`;

/** Human description of how a routine starts, e.g. «بعد الفجر بـ 20 دقيقة». */
export function describeStart(r: Pick<Routine, 'start_mode' | 'start_time' | 'start_prayer' | 'start_offset_min'>): string {
  if (r.start_mode === 'fixed') return r.start_time ? r.start_time.slice(0, 5) : '—';
  if (r.start_mode === 'prayer_relative') return r.start_prayer ? offsetPhrase(PrayerNameLabelAr[r.start_prayer], r.start_offset_min ?? 0) : '—';
  return 'بعد الروتين السابق';
}

/** Human description of how a routine ends, e.g. «لمدة ساعتين». */
export function describeEnd(r: Pick<Routine, 'end_mode' | 'end_time' | 'end_prayer' | 'end_offset_min' | 'duration_min'>): string {
  if (r.end_mode === 'fixed') return r.end_time ? r.end_time.slice(0, 5) : '—';
  if (r.end_mode === 'prayer_relative') return r.end_prayer ? offsetPhrase(PrayerNameLabelAr[r.end_prayer], r.end_offset_min ?? 0) : '—';
  return r.duration_min ? `لمدة ${formatDuration(r.duration_min, { genitive: true })}` : '—';
}

/** Small badge for a prayer-anchored block: «الفجر + 15» / «المغرب − 30» / «العصر». */
export function anchorBadge(prayer: PrayerName, offsetMin: number | undefined): string {
  const label = PrayerNameLabelAr[prayer];
  const o = offsetMin ?? 0;
  return o === 0 ? label : `${label} ${o > 0 ? '+' : '−'} ${Math.abs(o)}`;
}
