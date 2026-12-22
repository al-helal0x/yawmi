// OWNER: Member 2 — React side of the connection log.
import { useSyncExternalStore } from 'react';
import { syncDiag, type SyncSnapshot } from './syncDiag';

export const useSyncStatus = (): SyncSnapshot => useSyncExternalStore(syncDiag.subscribe, syncDiag.getSnapshot);
