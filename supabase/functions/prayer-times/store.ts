// تنفيذ PrayerStore فوق عميل Supabase بصلاحيات المستخدم (RLS تعمل).
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import type { PrayerInput, PrayerRow, PrayerStore } from './handler.ts';

export function supabasePrayerStore(client: SupabaseClient): PrayerStore {
  return {
    async findCached(userId, date, method) {
      const { data, error } = await client
        .from('prayer_cache')
        .select('*')
        .eq('user_id', userId)
        .eq('date', date)
        .eq('method', method)
        .is('deleted_at', null)
        .maybeSingle();
      if (error) throw error;
      return (data as PrayerRow | null) ?? null;
    },
    async save(userId, input: PrayerInput) {
      // فريد على (user_id, date, method): تحديث الصف إن وُجد (حتى لو كان بإحداثيات بعيدة أو محذوفاً ناعماً)
      const { data, error } = await client
        .from('prayer_cache')
        .upsert({ ...input, user_id: userId, deleted_at: null }, { onConflict: 'user_id,date,method' })
        .select('*')
        .single();
      if (error) throw error;
      return data as PrayerRow;
    },
  };
}
