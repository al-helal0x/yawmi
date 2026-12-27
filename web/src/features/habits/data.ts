// Member 3 (round L) — the rows every habits page reads.
import { useRows } from '@/shared/lib/useTable';
import { weekStartOfSettings } from './week';

export function useHabitsData() {
  const habits = useRows('habits');
  const logs = useRows('habit_logs');
  const settings = useRows('user_settings');
  return {
    habits: (habits.data ?? [])
      .filter((h) => h.active && !h.deleted_at)
      .sort((a, b) => a.sort_order - b.sort_order || (a.id < b.id ? -1 : 1)),
    logs: logs.data ?? [],
    weekStart: weekStartOfSettings(settings.data?.[0]?.week_start_day),
    loading: habits.isLoading || logs.isLoading || settings.isLoading,
    error: habits.error ?? logs.error ?? settings.error,
  };
}
