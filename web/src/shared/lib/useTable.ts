// OWNER: Manager. The ONLY data-access API features should use for the 11 synced tables.
//   const { data = [] } = useRows('ideas');
//   const save = useUpsertRow('ideas');   save.mutate({ title: 'x' })
//   const del = useSoftDelete('ideas');   del.mutate(id)
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient, type QueryClient } from '@tanstack/react-query';
import { supabase } from './supabase';
import { isDemo } from './env';
import type { TableMap, TableName } from '@/shared/types/entities';
import { createRowWriter, type Intent } from './rowWriter';
import type { Row } from './syncV2';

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

// ---- versioned writes (contracts/sync_v2.md) ----
const one = async (q: PromiseLike<{ data: unknown; error: unknown }>) => {
  const { data, error } = await q;
  if (error) throw error;
  return data as Row;
};
export const writer = createRowWriter(
  {
    upsert: (t, row) => one(supabase.from(t as TableName).upsert(row as never).select().single()),
    update: (t, id, patch) => one(supabase.from(t as TableName).update(patch as never).eq('id', id).select().single()),
    get: (t, id) => one(supabase.from(t as TableName).select('*').eq('id', id).maybeSingle()),
  },
  typeof localStorage === 'undefined' ? null : localStorage,
  () => crypto.randomUUID(),
);

const cachedRow = (qc: QueryClient, table: string, id: unknown) =>
  id ? qc.getQueriesData<Row[]>({ queryKey: [table] }).flatMap(([, d]) => (Array.isArray(d) ? d : [])).find((r) => r.id === id) : undefined;

/** The version is read in onMutate: it runs at save time even when the request waits for the network. */
function useVersionedWrite(table: TableName, mode: Intent['mode'], overwrite = false) {
  const qc = useQueryClient();
  const [intents] = useState(() => new WeakMap<object, Intent>());
  return {
    onMutate: (input: Row) => { intents.set(input, writer.prepare(table, input, mode, cachedRow(qc, table, input.id), overwrite)); },
    send: async (input: Row) => {
      const intent = intents.get(input) ?? writer.prepare(table, input, mode, cachedRow(qc, table, input.id), overwrite);
      const row = await writer.run(intent);
      // the next save must see the new version before the refetch answers
      qc.setQueriesData<Row[]>({ queryKey: [table] }, (d) => (Array.isArray(d) ? d.map((r) => (r.id === row.id ? { ...r, ...row } : r)) : d));
      return row;
    },
  };
}

/** Partial update of one existing row. */
export function useUpdateById<K extends TableName>(table: K) {
  const qc = useQueryClient();
  const write = useVersionedWrite(table, 'update');
  return useMutation({
    onMutate: write.onMutate,
    mutationFn: async (input: Row & { id: string }): Promise<TableMap[K]> => (await write.send(input)) as unknown as TableMap[K],
    onSuccess: () => qc.invalidateQueries({ queryKey: [table] }),
  });
}

/** `overwrite`: a backup import replaces rows without a version check. */
export function useUpsertRow<K extends TableName>(table: K, opts?: { overwrite?: boolean }) {
  const qc = useQueryClient();
  const write = useVersionedWrite(table, 'upsert', opts?.overwrite);
  return useMutation({
    onMutate: (row: Partial<TableMap[K]> & Record<string, unknown>) => { if (!isDemo) write.onMutate(row as Row); },
    mutationFn: async (row: Partial<TableMap[K]> & Record<string, unknown>): Promise<TableMap[K]> => {
      if (isDemo) {
        const id = (row as any).id ?? crypto.randomUUID();
        const rows = demoRows(table);
        const i = rows.findIndex((r) => r.id === id);
        const merged = { created_at: nowISO(), deleted_at: null, user_id: 'demo', ...(i >= 0 ? rows[i] : {}), ...row, id, updated_at: nowISO() };
        if (i >= 0) rows[i] = merged; else rows.push(merged);
        return merged as TableMap[K];
      }
      return (await write.send(row as Row)) as unknown as TableMap[K];
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: [table] }),
  });
}

export function useSoftDelete(table: TableName) {
  const qc = useQueryClient();
  const write = useVersionedWrite(table, 'update');
  const [inputs] = useState(() => new Map<string, Row>());
  return useMutation({
    onMutate: (id: string) => {
      if (isDemo) return;
      const input = { id, deleted_at: nowISO() };
      inputs.set(id, input);
      write.onMutate(input);
    },
    mutationFn: async (id: string) => {
      if (isDemo) { const r = demoRows(table).find((x) => x.id === id); if (r) r.deleted_at = nowISO(); return; }
      await write.send(inputs.get(id) ?? { id, deleted_at: nowISO() });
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
