// OWNER: Member 2 — data hooks for the schedule feature.
import { useEffect, useMemo, useState } from 'react';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import type { CalEvent, PrayerDay, UserSettings } from '@/shared/types/entities';
import { usePrayerTimes, usePrayerTimesMany } from '@/features/prayer/usePrayerTimes';
import { useUserSettings } from '@/features/settings/useSettings';
import { buildDay, dayTotals, type DayTotals } from './engine/buildDay';
import type { EngineBlock } from './engine/phase3';
import { weekDates } from './dates';

/** Re-renders every `ms` so "now" markers and in-progress gaps stay fresh. */
export function useNow(ms = 60_000): Date {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const t = setInterval(() => setNow(new Date()), ms);
    return () => clearInterval(t);
  }, [ms]);
  return now;
}

export interface UseDay {
  /** Rule W: skipped events of the day — they occupy no time; the day view lists them struck-through. */
  skipped: CalEvent[];
  blocks: EngineBlock[];
  gaps: Gap[];
  /** Rule P output (round B): generated prayers and the prayers an explicit block replaced. */
  prayers: import('./engine/prayerBlocks').PrayerBlock[];
  suppressed: import('@/shared/constants/phase4').PrayerKey[];
  prayer: PrayerDay | undefined;
  dayStart: Date;
  dayEnd: Date;
  settings: UserSettings;
  isLoading: boolean;
  /** Prayer times could not be loaded (offline, bad location…) — the engine used its fallback window. */
  prayerUnavailable: boolean;
}

/** Routines + events + prayer + settings → blocks & gaps for one day. */
export function useDay(dateISO: string): UseDay {
  const routines = useRows('routines');
  const events = useRows('events');
  const { settings, isLoading: settingsLoading } = useUserSettings();
  const { data: prayer, isLoading: prayerLoading } = usePrayerTimes(dateISO);

  const built = useMemo(
    () => buildDay(dateISO, routines.data ?? [], events.data ?? [], prayer, settings),
    [dateISO, routines.data, events.data, prayer, settings],
  );
  return {
    ...built,
    prayer,
    settings,
    isLoading: routines.isLoading || events.isLoading || settingsLoading || prayerLoading,
    prayerUnavailable: !prayerLoading && !prayer,
  };
}

export interface WeekDay { dateISO: string; blocks: ResolvedBlock[]; gaps: Gap[]; totals: DayTotals; prayerMissing: boolean }

/** Seven consecutive days starting at `startISO`. */
export function useWeekDays(startISO: string): { days: WeekDay[]; isLoading: boolean; settings: UserSettings } {
  const routines = useRows('routines');
  const events = useRows('events');
  const { settings, isLoading: settingsLoading } = useUserSettings();
  const dates = useMemo(() => weekDates(startISO), [startISO]);
  const { data: prayers, isLoading: prayerLoading } = usePrayerTimesMany(dates);

  const days = useMemo<WeekDay[]>(
    () => dates.map((dateISO, i) => {
      const { blocks, gaps } = buildDay(dateISO, routines.data ?? [], events.data ?? [], prayers[i], settings);
      return { dateISO, blocks, gaps, totals: dayTotals(blocks, gaps), prayerMissing: !prayers[i] };
    }),
    [dates, routines.data, events.data, prayers, settings],
  );
  return { days, isLoading: routines.isLoading || events.isLoading || settingsLoading || prayerLoading, settings };
}

/** Logs a finished activity (status: done) — what the «ابدأ» button does. */
export function useLogActivity() {
  const upsert = useUpsertRow('activities');
  return {
    isPending: upsert.isPending,
    log: (a: { goalId: string | null; title: string; domain: import('@/shared/types/enums').GoalDomain; minutes: number; startedAt?: string }) =>
      upsert.mutateAsync({
        goal_id: a.goalId,
        title: a.title,
        domain: a.domain,
        started_at: a.startedAt ?? new Date().toISOString(),
        duration_min: a.minutes,
        status: 'done',
      }),
  };
}
