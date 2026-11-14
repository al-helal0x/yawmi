// Member 3 — data access for sleep logs.
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { pick } from '../ideas/ui';
import type { SleepLog } from '@/shared/types/entities';

export const SLEEP_FIELDS = ['id', 'sleep_start', 'sleep_end', 'source', 'quality', 'notes'] as const;
export const sleepPayload = (l: SleepLog) => pick(l, SLEEP_FIELDS);

export const useSleepLogs = () => useRows('sleep_logs');
export const useSaveSleep = () => useUpsertRow('sleep_logs');
export const useDeleteSleep = () => useSoftDelete('sleep_logs');
