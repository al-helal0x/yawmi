// Member 3 — data access for ideas. Only useRows/useUpsertRow/useSoftDelete + the search_ideas RPC.
import { useEffect, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import type { Idea } from '@/shared/types/entities';
import type { IdeaKind } from '@/shared/types/enums';
import { localSearch } from './filter';
import { pick } from './ui';

/** columns we are allowed to send back (never `search`, which is a generated column) */
export const IDEA_FIELDS = ['id', 'title', 'body', 'kind', 'status', 'priority', 'tags', 'source', 'remind_at', 'remind_prayer', 'remind_offset_min', 'remind_date', 'remind_before_min', 'group_name', 'link_url', 'meta', 'pinned'] as const;
export type IdeaPayload = Pick<Idea, (typeof IDEA_FIELDS)[number]>;

export function ideaPayload(i: Idea): IdeaPayload { return pick(i, IDEA_FIELDS) as IdeaPayload; }

export function newIdea(p: { title: string; kind?: IdeaKind; body?: string | null; tags?: string[] }): Omit<IdeaPayload, 'id'> {
  return {
    title: p.title.trim(), body: p.body?.trim() ? p.body.trim() : null, kind: p.kind ?? 'other', status: 'inbox', priority: 0,
    tags: p.tags ?? [], source: 'typed', remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: null, remind_before_min: [], group_name: null, link_url: null, meta: {}, pinned: false,
  };
}

export const useIdeas = () => useRows('ideas');
export const useSaveIdea = () => useUpsertRow('ideas');
export const useDeleteIdea = () => useSoftDelete('ideas');

export function useDebounced<T>(value: T, ms = 300): T {
  const [v, setV] = useState(value);
  useEffect(() => { const t = setTimeout(() => setV(value), ms); return () => clearTimeout(t); }, [value, ms]);
  return v;
}

/** Full-text search through RPC `search_ideas` (Demo / failure → local search). */
export function useIdeaSearch(q: string, all: Idea[]) {
  const query = q.trim();
  const enabled = query.length > 0 && !isDemo;
  const rpc = useQuery({
    queryKey: ['ideas-search', query],
    enabled,
    queryFn: async (): Promise<Idea[]> => {
      const { data, error } = await supabase.rpc('search_ideas', { q: query });
      if (error) throw error;
      return (data ?? []) as Idea[];
    },
  });
  if (!query) return { results: all, loading: false, failed: false };
  if (isDemo || rpc.isError) return { results: localSearch(all, query), loading: false, failed: !isDemo && rpc.isError };
  return { results: rpc.data ?? [], loading: rpc.isLoading, failed: false };
}
