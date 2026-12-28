// OWNER: Member 2 — data access for backup. Reads: Edge Function `export-data` (all rows incl. soft-deleted) or, in Demo,
// the in-memory rows (non-deleted only: the shared store cannot list deleted rows — see DELIVERY_NOTES). Writes: useUpsertRow.
import { useCallback } from 'react';
import { isDemo } from '@/shared/lib/env';
import { supabase } from '@/shared/lib/supabase';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { TABLES, type TableName } from '@/shared/types/entities';
import { buildBackup, normalizeExport, type BackupFile } from './exportBackup';
import type { LocalState, Row } from './planImport';

/** In Demo: the rows currently in memory. Elsewhere: empty (no queries are made). `isDemo` is a build-time constant, so hook order is stable. */
function useDemoTables(): Partial<Record<TableName, Row[]>> {
  const out: Partial<Record<TableName, Row[]>> = {};
  if (isDemo) for (const t of TABLES) out[t] = (useRows(t).data ?? []) as unknown as Row[]; // eslint-disable-line react-hooks/rules-of-hooks
  return out;
}

/** One upsert function for all tables. Runs ≤ 25 requests at a time inside a batch. */
function useUpsertAll() {
  const m: Record<string, ReturnType<typeof useUpsertRow>> = {};
  for (const t of TABLES) m[t] = useUpsertRow(t, { overwrite: true }); // eslint-disable-line react-hooks/rules-of-hooks
  return useCallback(async (table: TableName, rows: Row[]) => {
    const LIMIT = 25;
    let i = 0;
    const worker = async () => { while (i < rows.length) { const row = rows[i++]; await m[table].mutateAsync(row); } };
    await Promise.all(Array.from({ length: Math.min(LIMIT, rows.length) }, worker));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
}

export function useBackupData() {
  const demo = useDemoTables();
  const upsertBatch = useUpsertAll();

  /** The complete current data as a backup file. */
  const load = useCallback(async (): Promise<BackupFile> => {
    if (isDemo) return buildBackup(demo);
    const { data, error } = await supabase.functions.invoke('export-data', { method: 'GET' });
    if (error) throw error;
    return normalizeExport(data);
  }, [demo]);

  return { load, upsertBatch };
}

/** id + updated_at of every local row (what planImport compares against). */
export function localStateOf(file: BackupFile): LocalState {
  const out: LocalState = {};
  for (const t of TABLES) out[t] = (file.tables[t] ?? []).map((r) => ({ id: r.id as string, updated_at: (r.updated_at as string | undefined) ?? null }));
  return out;
}
