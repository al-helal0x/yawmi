// OWNER: Member 2 — usePrayerTimes(dateISO): { data, isLoading }.
import { useQueries, useQuery } from '@tanstack/react-query';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import { useUserSettings } from '@/features/settings/useSettings';
import { fetchPrayerDay } from './prayerApi';

type Loc = Pick<UserSettings, 'latitude' | 'longitude' | 'prayer_method'>;

function options(dateISO: string, s: Loc) {
  const { latitude, longitude, prayer_method: method } = s;
  return {
    queryKey: ['prayer-times', dateISO, latitude?.toFixed(2) ?? null, longitude?.toFixed(2) ?? null, method],
    queryFn: () => fetchPrayerDay({ dateISO, latitude: latitude as number, longitude: longitude as number, method }),
    enabled: latitude != null && longitude != null,
    staleTime: Infinity,
    gcTime: 24 * 60 * 60 * 1000,
    retry: 1,
  };
}

/** Changing the user's location or calculation method changes the key, so times refresh automatically. */
export function usePrayerTimes(dateISO: string): { data: PrayerDay | undefined; isLoading: boolean } {
  const { settings } = useUserSettings();
  const q = useQuery(options(dateISO, settings));
  return { data: q.data, isLoading: q.isLoading };
}

/** Same data for several days at once (week view). Result order matches `dates`. */
export function usePrayerTimesMany(dates: string[]): { data: (PrayerDay | undefined)[]; isLoading: boolean } {
  const { settings } = useUserSettings();
  const results = useQueries({ queries: dates.map((d) => options(d, settings)) });
  return { data: results.map((r) => r.data), isLoading: results.some((r) => r.isLoading) };
}
