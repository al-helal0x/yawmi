// Member 3 (round L) — the add / edit form as plain data: draft <-> habit row, with validation.
import type { PrayerName } from '@/shared/types/enums';
import type { Habit } from '@/shared/types/entities';
import { strings as s } from './strings';

export const HABIT_COLORS = ['#0f5c5c', '#8a5a14', '#5b4b8a', '#2f6b3c', '#9a4a3a'];
export const HABIT_PRAYERS: PrayerName[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

export type Freq = 'daily' | 'days' | 'weekly';
export type TimeMode = 'any' | 'prayer' | 'time';
export type Measure = 'check' | 'count' | 'minutes';

export interface Draft {
  title: string; color: string; freq: Freq; daysMask: number; weeklyCount: string;
  timeMode: TimeMode; prayer: PrayerName; time: string; measure: Measure; target: string; unit: string;
}

export function draftOf(h?: Habit): Draft {
  return {
    title: h?.title ?? '',
    color: h?.color ?? HABIT_COLORS[0],
    freq: (h?.freq as Freq | undefined) ?? 'daily',
    daysMask: h?.days_mask ?? 0,
    weeklyCount: String(h?.weekly_count || 3),
    timeMode: (h?.time_mode as TimeMode | undefined) ?? 'any',
    prayer: h?.prayer ?? 'fajr',
    time: h?.time_of_day?.slice(0, 5) ?? '',
    measure: (h?.measure as Measure | undefined) ?? 'check',
    target: h && h.measure !== 'check' ? String(h.target) : '',
    unit: h?.unit ?? '',
  };
}

export const SUGGESTIONS: { title: string; patch: Partial<Draft> }[] = [
  { title: s.suggestions.water, patch: { measure: 'count', target: '8', unit: s.cups } },
  { title: s.suggestions.walk, patch: { measure: 'minutes', target: '15', unit: '' } },
  { title: s.suggestions.adhkar, patch: { measure: 'check', target: '', unit: '' } },
];

const wholeNumber = (text: string): number | null => (/^\d+$/.test(text.trim()) ? Number(text.trim()) : null);

export type HabitFields = Pick<Habit, 'title' | 'color' | 'freq' | 'days_mask' | 'weekly_count' | 'time_mode' | 'prayer' | 'time_of_day' | 'measure' | 'target' | 'unit'>;

/** The editable columns, with the unused ones of each choice cleared; or the message to show. */
export function fieldsOf(d: Draft): { fields: HabitFields } | { error: string } {
  const title = d.title.trim();
  if (!title) return { error: s.errTitle };
  if (d.freq === 'days' && (d.daysMask & 127) === 0) return { error: s.errDays };
  const weekly = wholeNumber(d.weeklyCount);
  if (d.freq === 'weekly' && (weekly === null || weekly < 1 || weekly > 7)) return { error: s.errWeekly };
  if (d.timeMode === 'time' && !/^\d{2}:\d{2}$/.test(d.time)) return { error: s.errTime };
  const target = d.measure === 'check' ? 1 : wholeNumber(d.target);
  if (target === null || target < 1) return { error: s.errTarget };
  return {
    fields: {
      title,
      color: d.color,
      freq: d.freq,
      days_mask: d.freq === 'days' ? d.daysMask & 127 : 0,
      weekly_count: d.freq === 'weekly' ? (weekly as number) : 0,
      time_mode: d.timeMode,
      prayer: d.timeMode === 'prayer' ? d.prayer : null,
      time_of_day: d.timeMode === 'time' ? d.time : null,
      measure: d.measure,
      target,
      unit: d.measure === 'count' ? d.unit.trim() || null : null,
    },
  };
}

/** A new habit starts today and goes to the end of the list. */
export const newHabitRow = (fields: HabitFields, habits: readonly Habit[], todayISO: string) => ({
  ...fields,
  goal_id: null,
  start_date: todayISO,
  sort_order: habits.reduce((max, h) => Math.max(max, h.sort_order), 0) + 1,
  active: true,
});
