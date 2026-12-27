// Member 3 (round M) — the rows the routine screens read.
import { useRows } from '@/shared/lib/useTable';
import { weekStartOfSettings } from './week';

export function useStepData() {
  const lists = useRows('step_lists');
  const logs = useRows('step_logs');
  const settings = useRows('user_settings');
  return {
    lists: (lists.data ?? [])
      .filter((l) => !l.deleted_at)
      .sort((a, b) => a.sort_order - b.sort_order || (a.id < b.id ? -1 : 1)),
    logs: logs.data ?? [],
    weekStart: weekStartOfSettings(settings.data?.[0]?.week_start_day),
    loading: lists.isLoading || logs.isLoading || settings.isLoading,
    error: lists.error ?? logs.error ?? settings.error,
  };
}
