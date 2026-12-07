// OWNER: Member 2 — partial update of ONE existing row by id. A partial `upsert({ id, field })` is an INSERT ... ON CONFLICT and fails on a
// real database with NOT NULL columns (`title`...) before the conflict is even resolved; this uses `.update(patch).eq('id', id)` instead.
// Demo mode has no such constraint: it merges into the in-memory row through the shared upsert hook (the store is private to useTable.ts).
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import { useUpsertRow } from '@/shared/lib/useTable';
import type { TableMap, TableName } from '@/shared/types/entities';

export type RowPatch<K extends TableName> = Partial<Omit<TableMap[K], 'id' | 'user_id' | 'created_at' | 'updated_at'>>;

export function useUpdateRow<K extends TableName>(table: K) {
  const qc = useQueryClient();
  const demoUpsert = useUpsertRow(table);
  return useMutation({
    mutationFn: async ({ id, patch }: { id: string; patch: RowPatch<K> }): Promise<TableMap[K]> => {
      if (isDemo) return demoUpsert.mutateAsync({ ...(patch as Record<string, unknown>), id } as never);
      const { data, error } = await supabase.from(table).update(patch as never).eq('id', id).select().single();
      if (error) throw error;
      return data as TableMap[K];
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: [table] }),
  });
}
