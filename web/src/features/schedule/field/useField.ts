// OWNER: Member 2 — data glue of the field mode: builds the items from the plan (today and yesterday), events and sleep logs,
// reads `field_mode` / `field_state.skipped`, and saves answers (every write is idempotent: stable ids, update-not-add).
import { useCallback, useMemo } from 'react';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { useSaveSettingsPatch } from '@/features/settings/useSettings';
import { addDaysISO } from '../dates';
import { useDay, type UseDay } from '../hooks';
import { runOccurrence } from '../occurrenceUi';
import { buildFieldItems, type FieldDetail } from './fieldItems';
import { pendingQuestions, type BlockAnswerKind, type QuestionType } from './fieldLogic';
import {
  departureTime, planBlockWrites, prayerEventPayload, skippedRefs, sleepWindow, wakeTime, withSkipped, type DepartChoice, type EndSpec,
} from './fieldWrites';
import { appendMeasurements, prayerMeasurements } from './measureLog';
import { stableId } from './uuid';
import type { GoalDomain } from '@/shared/types/enums';

export interface Question { type: QuestionType; ref: string; detail: FieldDetail }
export interface ActivityTarget { title: string; domain: GoalDomain; goalId: string | null }

export function useField(todayISO: string, today: UseDay, now: Date) {
  const yesterdayISO = addDaysISO(todayISO, -1);
  const yesterday = useDay(yesterdayISO);
  const events = useRows('events');
  const routines = useRows('routines');
  const activities = useRows('activities');
  const sleepLogs = useRows('sleep_logs');
  const upsertEvent = useUpsertRow('events');
  const upsertActivity = useUpsertRow('activities');
  const upsertSleep = useUpsertRow('sleep_logs');
  const removeActivity = useSoftDelete('activities');
  const saveSettings = useSaveSettingsPatch();

  const enabled = !!today.settings.field_mode;
  const built = useMemo(() => buildFieldItems({
    todayISO,
    today: { dateISO: todayISO, day: today, prayer: today.prayer },
    yesterday: yesterday.isLoading ? null : { dateISO: yesterdayISO, day: yesterday, prayer: yesterday.prayer },
    events: events.data ?? [], sleepLogs: sleepLogs.data ?? [],
  }), [todayISO, yesterdayISO, today, yesterday, events.data, sleepLogs.data]);

  const nowMin = Math.round((now.getTime() - built.todayMidnight.getTime()) / 60000);
  const skipped = skippedRefs(today.settings.field_state);
  const pending = useMemo(() => pendingQuestions(enabled, skipped, nowMin, built.items), [enabled, skipped.join('|'), nowMin, built.items]);  // eslint-disable-line react-hooks/exhaustive-deps

  const toQuestion = (q: { type: QuestionType; ref: string }): Question | null => {
    const detail = built.details.get(q.ref);
    return detail ? { ...q, detail } : null;
  };
  const current = pending.now.map(toQuestion).find((q): q is Question => q !== null) ?? null;
  const missed = pending.missed.map(toQuestion).filter((q): q is Question => q !== null);

  const dayOf = (iso: string) => (iso === todayISO ? today : yesterday);

  const skip = useCallback(async (ref: string): Promise<boolean> => {
    try { await saveSettings.save({ field_state: withSkipped(today.settings.field_state, ref, new Date()) }); return true; } catch { return false; }
  }, [saveSettings, today.settings.field_state]);

  const answerBlock = useCallback(async (d: Extract<FieldDetail, { type: 'block' }>, answer: BlockAnswerKind, end: EndSpec, target?: ActivityTarget): Promise<boolean> => {
    const routine = (routines.data ?? []).find((r) => r.id === d.routineId);
    const w = planBlockWrites(d, answer, end, new Date());
    if (!routine || !w) return false;
    const day = dayOf(d.dateISO);
    const out = runOccurrence({ routine, dateISO: d.dateISO, routines: routines.data ?? [], events: events.data ?? [], prayer: day.prayer, settings: day.settings }, w.action);
    if (!out.ok) return false;
    try {
      await upsertEvent.mutateAsync(out.event);
      if (w.activity) {
        await upsertActivity.mutateAsync({
          id: w.activity.id, goal_id: target?.goalId ?? null, title: target?.title ?? d.title, domain: target?.domain ?? 'other',
          started_at: w.activity.startedAt, duration_min: w.activity.minutes, status: 'done',
        });
      } else if ((activities.data ?? []).some((a) => a.id === w.staleActivityId && !a.deleted_at)) {
        await removeActivity.mutateAsync(w.staleActivityId);   // the answer changed to «planned»: the one activity of this question goes away
      }
      return true;
    } catch { return false; }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [routines.data, events.data, activities.data, today, yesterday, upsertEvent, upsertActivity, removeActivity]);

  const prayerDepart = useCallback(async (d: Extract<FieldDetail, { type: 'prayer' }>, c: DepartChoice): Promise<boolean> => {
    const departAt = departureTime(c, new Date(), todayISO);
    if (c.kind !== 'home' && !departAt) return false;
    try { await upsertEvent.mutateAsync(prayerEventPayload(d, todayISO, { departAt, doneAt: null, home: c.kind === 'home' })); return true; } catch { return false; }
  }, [todayISO, upsertEvent]);

  const prayerDone = useCallback(async (d: Extract<FieldDetail, { type: 'prayer' }>, doneAt: Date): Promise<boolean> => {
    const departIso = d.event?.actual_start_at ?? null;
    if (departIso && doneAt.getTime() <= Date.parse(departIso)) return false;
    try {
      await upsertEvent.mutateAsync(prayerEventPayload(d, todayISO, { departAt: null, doneAt, home: false }));
      const mid = built.todayMidnight.getTime();
      appendMeasurements(prayerMeasurements({
        prayer: d.prayer, isoDow: ((built.todayMidnight.getDay() + 6) % 7) + 1, stored: today.settings.prayer_settings, at: doneAt,
        departMin: departIso ? Math.round((Date.parse(departIso) - mid) / 60000) : null, doneMin: Math.round((doneAt.getTime() - mid) / 60000),
      }));
      return true;
    } catch { return false; }
  }, [todayISO, upsertEvent, built.todayMidnight, today.settings.prayer_settings]);

  const wake = useCallback(async (d: Extract<FieldDetail, { type: 'wake' }>, at: Date): Promise<boolean> => {
    const bedtime = yesterday.dayEnd instanceof Date && !Number.isNaN(yesterday.dayEnd.getTime()) ? yesterday.dayEnd : null;
    try { await upsertSleep.mutateAsync({ id: stableId(`${d.dateISO}|sleep`), ...sleepWindow(at, bedtime), source: 'manual', quality: null, notes: null }); return true; } catch { return false; }
  }, [upsertSleep, yesterday.dayEnd]);

  return {
    enabled, current, missed, built, skip, answerBlock, prayerDepart, prayerDone, wake, wakeTime,
    routines: routines.data ?? [], isPending: upsertEvent.isPending || upsertActivity.isPending || upsertSleep.isPending || saveSettings.isPending,
  };
}
export type FieldApi = ReturnType<typeof useField>;
