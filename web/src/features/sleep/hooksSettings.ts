// Member 3 — read-only access to the sleep-target fields of user_settings (works in Demo with no row).
import { useRows } from '@/shared/lib/useTable';
import type { AdherenceSettings } from './sleepAdherence';

export interface SleepTargets extends AdherenceSettings { week_start_day: number }
export function useSleepTargets(): SleepTargets {
  const { data = [] } = useRows('user_settings');
  const r = data[0];
  const wsd = r?.week_start_day;
  return {
    target_bedtime: r?.target_bedtime ?? null, bedtime_tolerance_min: r?.bedtime_tolerance_min,
    target_wake_time: r?.target_wake_time ?? null, wake_tolerance_min: r?.wake_tolerance_min,
    week_start_day: wsd && wsd >= 1 && wsd <= 7 ? wsd : 6,
  };
}
