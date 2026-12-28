// OWNER: Member 2 — partial update of ONE existing row by id. A partial `upsert({ id, field })` is an INSERT ... ON CONFLICT and fails on a
// real database with NOT NULL columns (`title`...) before the conflict is even resolved; this goes through `useUpdateById` (versioned `.update`) instead.
// Demo mode has no such constraint: it merges into the in-memory row through the shared upsert hook (the store is private to useTable.ts).
import { isDemo } from '@/shared/lib/env';
import { useUpdateById, useUpsertRow } from '@/shared/lib/useTable';
import type { TableMap, TableName } from '@/shared/types/entities';

export type RowPatch<K extends TableName> = Partial<Omit<TableMap[K], 'id' | 'user_id' | 'created_at' | 'updated_at'>>;

export function useUpdateRow<K extends TableName>(table: K) {
  const demoUpsert = useUpsertRow(table);
  const update = useUpdateById(table);
  // `rev`: the version the screen was opened on, when it has one.
  type Input = { id: string; patch: RowPatch<K>; rev?: number };
  const toRow = ({ id, patch, rev }: Input) => ({ ...(patch as Record<string, unknown>), id, ...(rev === undefined ? {} : { rev }) });
  const target = isDemo ? demoUpsert : update;
  return {
    mutate: (v: Input) => target.mutate(toRow(v) as never),
    mutateAsync: (v: Input): Promise<TableMap[K]> => target.mutateAsync(toRow(v) as never) as Promise<TableMap[K]>,
    isPending: target.isPending,
    error: target.error,
  };
}
