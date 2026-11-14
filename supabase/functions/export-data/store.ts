// تنفيذ ExportStore فوق عميل Supabase بصلاحيات المستخدم؛ يجلب على دفعات (حد PostgREST الافتراضي 1000 صف).
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import type { ExportStore } from './handler.ts';

const PAGE = 1000;

export function supabaseExportStore(client: SupabaseClient): ExportStore {
  return {
    async fetchAll(userId, table) {
      const out: Record<string, unknown>[] = [];
      for (let from = 0; ; from += PAGE) {
        const { data, error } = await client
          .from(table)
          .select('*')
          .eq('user_id', userId)
          .order('created_at', { ascending: true })
          .order('id', { ascending: true })
          .range(from, from + PAGE - 1);
        if (error) throw error;
        out.push(...((data ?? []) as Record<string, unknown>[]));
        if (!data || data.length < PAGE) break;
      }
      return out;
    },
  };
}
