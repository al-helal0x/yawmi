// OWNER: Member 2 — user_settings access (single row per user; `unique (user_id)` in the schema).
import { useCallback } from 'react';
import { isDemo } from '@/shared/lib/env';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { useUpdateRow } from '@/features/schedule/useUpdateRow';
import type { UserSettings } from '@/shared/types/entities';
import { DEFAULT_BEDTIME_TOLERANCE_MIN, DEFAULT_WAKE_TOLERANCE_MIN } from '@/shared/constants/phase2';
import { DEFAULT_TRIP_MARGIN_MIN } from '@/shared/constants/phase3';

const deviceTimezone = () => {
  try { return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC'; } catch { return 'UTC'; }
};

/** Used until the user saves a row (Demo mode, or while onboarding is pending). Location = Makkah. */
export function defaultSettings(): UserSettings {
  return {
    id: '', user_id: '', created_at: '', updated_at: '', deleted_at: null,
    display_name: null, locale: 'ar', timezone: deviceTimezone(),
    city: 'مكة المكرمة', latitude: 21.4225, longitude: 39.8262,
    prayer_method: 3, theme: 'system', week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10,
    target_bedtime: null, bedtime_tolerance_min: DEFAULT_BEDTIME_TOLERANCE_MIN, target_wake_time: null, wake_tolerance_min: DEFAULT_WAKE_TOLERANCE_MIN,
    // Phase 3: fixed times (no prayer anchor) and the default trip margin.
    bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null, wake_offset_min: 0, trip_margin_min: DEFAULT_TRIP_MARGIN_MIN, prayer_settings: null, field_mode: false, field_state: {},
  };
}

export type SettingsPatch = Partial<Omit<UserSettings, 'id' | 'user_id' | 'created_at' | 'updated_at' | 'deleted_at'>>;

export function useUserSettings() {
  const q = useRows('user_settings');
  const row = q.data?.[0];
  const settings: UserSettings = row ?? defaultSettings();
  const isConfigured = !!row && row.latitude != null && row.longitude != null;
  return { settings, row, isConfigured, isLoading: q.isLoading, isError: q.isError, refetch: q.refetch };
}

/** Saves settings, always reusing the existing row id so the unique(user_id) constraint holds. */
export function useSaveSettings() {
  const { row } = useUserSettings();
  const upsert = useUpsertRow('user_settings');
  const update = useUpdateRow('user_settings');
  const save = useCallback(
    (patch: SettingsPatch) => {
      if (row) return update.mutateAsync({ id: row.id, patch });
      // First save: start from the defaults, but never send server-owned columns.
      const { id: _id, user_id: _u, created_at: _c, updated_at: _up, deleted_at: _d, ...defaults } = defaultSettings();
      return upsert.mutateAsync({ ...defaults, ...patch });
    },
    [row, upsert, update],
  );
  return { save, isPending: upsert.isPending || update.isPending, error: upsert.error ?? update.error };
}

/** Contract §8.2: reads the newest row first, then writes the whole `prayer_settings` object (last write wins). */
export function useSavePrayerSettings() {
  const { refetch } = useUserSettings();
  const upsert = useUpsertRow('user_settings');
  const update = useUpdateRow('user_settings');
  const save = useCallback(
    async (prayer_settings: UserSettings['prayer_settings']) => {
      const fresh = await refetch();
      if (fresh.isError) throw fresh.error;   // never insert a second row because a read did not complete
      const row = fresh.data?.[0];
      if (row) return update.mutateAsync({ id: row.id, patch: { prayer_settings } });
      const { id: _id, user_id: _u, created_at: _c, updated_at: _up, deleted_at: _d, ...defaults } = defaultSettings();
      return upsert.mutateAsync({ ...defaults, prayer_settings });
    },
    [refetch, upsert, update],
  );
  return { save, isPending: upsert.isPending || update.isPending };
}

/** Writes a patch of settings after reading the NEWEST row (never from a stale copy). Used by the field-mode switch. */
export function useSaveSettingsPatch() {
  const { refetch } = useUserSettings();
  const upsert = useUpsertRow('user_settings');
  const update = useUpdateRow('user_settings');
  const save = useCallback(
    async (patch: SettingsPatch) => {
      const fresh = await refetch();
      if (fresh.isError) throw fresh.error;
      const row = fresh.data?.[0];
      if (row) return update.mutateAsync({ id: row.id, patch });
      const { id: _id, user_id: _u, created_at: _c, updated_at: _up, deleted_at: _d, ...defaults } = defaultSettings();
      // A page that does not own the location must not store the Demo fallback as the user's place.
      const noPlace = isDemo ? {} : { city: null, latitude: null, longitude: null };
      return upsert.mutateAsync({ ...defaults, ...noPlace, ...patch });
    },
    [refetch, upsert, update],
  );
  return { save, isPending: upsert.isPending || update.isPending };
}
