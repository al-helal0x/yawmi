// OWNER: Manager. The ONLY data-access API features should use for the 11 synced tables.
//   const { data = [] } = useRows('ideas');
//   const save = useUpsertRow('ideas');   save.mutate({ title: 'x' })
//   const del = useSoftDelete('ideas');   del.mutate(id)
import { useMutation, useQuery, useQueryClient, type QueryClient } from '@tanstack/react-query';
import { supabase } from './supabase';
import { isDemo } from './env';
import type { TableMap, TableName } from '@/shared/types/entities';

// ---- demo-mode in-memory store ----
const demo: Record<string, any[]> = {};
const demoRows = (t: string) => (demo[t] ??= []);
const nowISO = () => new Date().toISOString();

/** Supabase returns at most 1000 rows per request: read page by page until a short page. */
export async function fetchAll<T>(page: (from: number, to: number) => PromiseLike<{ data: T[] | null; error: unknown }>, size = 1000): Promise<T[]> {
  const rows: T[] = [];
  for (;;) {
    const { data, error } = await page(rows.length, rows.length + size - 1);
    if (error) throw error;
    rows.push(...(data ?? []));
    if ((data?.length ?? 0) < size) return rows;
  }
}

export function useRows<K extends TableName>(table: K, opts?: { includeDeleted?: boolean }) {
  return useQuery({
    queryKey: [table],
    queryFn: async (): Promise<TableMap[K][]> => {
      if (isDemo) return demoRows(table).filter((r) => opts?.includeDeleted || !r.deleted_at) as TableMap[K][];
      return (await fetchAll((from, to) => {
        let q = supabase.from(table).select('*');
        if (!opts?.includeDeleted) q = q.is('deleted_at', null);
        return q.order('updated_at', { ascending: false }).order('id').range(from, to);
      })) as TableMap[K][];
    },
  });
}

export function useUpsertRow<K extends TableName>(table: K) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (row: Partial<TableMap[K]> & Record<string, unknown>): Promise<TableMap[K]> => {
      const id = (row as any).id ?? crypto.randomUUID();
      if (isDemo) {
        const rows = demoRows(table);
        const i = rows.findIndex((r) => r.id === id);
        const merged = { created_at: nowISO(), deleted_at: null, user_id: 'demo', ...(i >= 0 ? rows[i] : {}), ...row, id, updated_at: nowISO() };
        if (i >= 0) rows[i] = merged; else rows.push(merged);
        return merged as TableMap[K];
      }
      const { data, error } = await supabase.from(table).upsert({ ...row, id }).select().single();
      if (error) throw error;
      return data as TableMap[K];
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: [table] }),
  });
}

export function useSoftDelete(table: TableName) {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      if (isDemo) { const r = demoRows(table).find((x) => x.id === id); if (r) r.deleted_at = nowISO(); return; }
      const { error } = await supabase.from(table).update({ deleted_at: nowISO() }).eq('id', id);
      if (error) throw error;
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: [table] }),
  });
}

/** Called once by Providers (Member 2): invalidates queries on any remote change. */
export function subscribeRealtime(qc: QueryClient, tables: readonly TableName[]) {
  if (isDemo) return () => {};
  const ch = supabase.channel('yawmi-sync');
  tables.forEach((t) => ch.on('postgres_changes', { event: '*', schema: 'public', table: t }, () => qc.invalidateQueries({ queryKey: [t] })));
  ch.subscribe();
  return () => { supabase.removeChannel(ch); };
}
