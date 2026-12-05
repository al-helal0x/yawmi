// OWNER: Member 2 (half B2) — saves §4 occurrence / exception events built by the engine.
import { useCallback } from 'react';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { runOccurrence, type OccurrenceAction, type OccurrenceOutcome } from './occurrenceUi';

export function useOccurrence(dateISO: string, prayer: PrayerDay | undefined, settings: UserSettings) {
  const routines = useRows('routines');
  const events = useRows('events');
  const upsert = useUpsertRow('events');
  const run = useCallback(async (routine: Routine, action: OccurrenceAction): Promise<OccurrenceOutcome> => {
    const r = runOccurrence({ routine, dateISO, routines: routines.data ?? [], events: events.data ?? [], prayer, settings }, action);
    if (!r.ok) return r;
    try { await upsert.mutateAsync(r.event); return r; } catch { return { ok: false, error: 'save_failed' }; }
  }, [dateISO, routines.data, events.data, prayer, settings, upsert]);
  return { run, isPending: upsert.isPending };
}
