// OWNER: Member 2 — data glue of «ورد اليوم»: reads the segments, the tests and `user_settings.quran`, and appends recitations.
import { useCallback, useMemo } from 'react';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { useUserSettings } from '@/features/settings/useSettings';
import type { QuranSettings } from '../engine/quranEngine';
import { doneToday, toEngineSegments, toEngineTests, wardCounts, wardPlan, type TestPayload } from './wardLogic';

export function useWard(todayISO: string) {
  const segs = useRows('quran_segments');
  const tests = useRows('quran_tests');
  const { settings, isLoading: settingsLoading } = useUserSettings();
  const upsert = useUpsertRow('quran_tests');
  const remove = useSoftDelete('quran_tests');
  const quran = settings.quran ?? null;

  const segments = useMemo(() => toEngineSegments(segs.data ?? []), [segs.data]);
  const engineTests = useMemo(() => toEngineTests(tests.data ?? []), [tests.data]);
  const plan = useMemo(() => wardPlan(segments, engineTests, todayISO, quran as Partial<QuranSettings> | null), [segments, engineTests, todayISO, quran]);
  const done = useMemo(() => doneToday(engineTests, todayISO), [engineTests, todayISO]);
  const counts = useMemo(() => wardCounts(plan, done), [plan, done]);
  const rowById = useMemo(() => new Map((segs.data ?? []).filter((r) => !r.deleted_at).map((r) => [r.id, r])), [segs.data]);

  /** Appends ONE new test row. Resolves its id, or null when saving did not complete. */
  const record = useCallback(async (p: TestPayload): Promise<string | null> => {
    try { return (await upsert.mutateAsync({ ...p })).id; } catch { return null; }
  }, [upsert]);
  /** «تراجع»: soft delete of one test row. */
  const undo = useCallback(async (testId: string): Promise<boolean> => {
    try { await remove.mutateAsync(testId); return true; } catch { return false; }
  }, [remove]);

  return {
    enabled: !!quran, isLoading: segs.isLoading || tests.isLoading || settingsLoading, hasSegments: segments.length > 0,
    plan, done, counts, rowById, record, undo, isPending: upsert.isPending || remove.isPending,
  };
}
export type WardApi = ReturnType<typeof useWard>;
