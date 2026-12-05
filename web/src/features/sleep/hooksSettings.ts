// Member 3 — read-only access to the sleep-target fields of user_settings (works in Demo with no row).
import { useRows } from '@/shared/lib/useTable';
import { usePrayerTimesMany } from '../prayer/usePrayerTimes';
import { prayerDatesNeeded, type AdherenceLog, type AdherenceSettings, type PrayerTimesByDate } from './sleepAdherence';

export interface SleepTargets extends AdherenceSettings { week_start_day: number }
export function useSleepTargets(): SleepTargets {
  const { data = [] } = useRows('user_settings');
  const r = data[0];
  const wsd = r?.week_start_day;
  return {
    target_bedtime: r?.target_bedtime ?? null, bedtime_tolerance_min: r?.bedtime_tolerance_min,
    target_wake_time: r?.target_wake_time ?? null, wake_tolerance_min: r?.wake_tolerance_min,
    bedtime_prayer: r?.bedtime_prayer ?? null, bedtime_offset_min: r?.bedtime_offset_min ?? 0,
    wake_prayer: r?.wake_prayer ?? null, wake_offset_min: r?.wake_offset_min ?? 0,
    week_start_day: wsd && wsd >= 1 && wsd <= 7 ? wsd : 6,
  };
}

/** Rule S: prayer times for the nights/wake dates of these logs — fetched only when a target is prayer-anchored. */
export function useSleepPrayerMap(settings: AdherenceSettings, logs: AdherenceLog[]): PrayerTimesByDate {
  const anchored = !!settings.bedtime_prayer || !!settings.wake_prayer;
  const dates = anchored ? prayerDatesNeeded(logs) : [];
  const { data } = usePrayerTimesMany(dates);
  const map: PrayerTimesByDate = {};
  data.forEach((p, i) => { if (p) map[dates[i]] = { fajr: p.fajr, sunrise: p.sunrise, dhuhr: p.dhuhr, asr: p.asr, maghrib: p.maghrib, isha: p.isha }; });
  return map;
}
