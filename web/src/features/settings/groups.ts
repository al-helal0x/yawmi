// OWNER: Member 2 — pure logic of the settings groups (contracts/navigation_ui.md §5): what each page owns, checks and writes.
import type { UserSettings } from '@/shared/types/entities';
import { draftToPatch, validateSettings, type SettingsDraft, type SettingsErrors } from './settingsDraft';
import type { SettingsPatch } from './useSettings';
import { PRAYER_METHODS, WEEK_START_OPTIONS, strings } from './strings';

/** «المظهر» has no setting on the web today, so the group is not listed. */
export const GROUP_IDS = ['account', 'location', 'day', 'reminders', 'data'] as const;
export type GroupId = (typeof GROUP_IDS)[number];
export const isGroupId = (v: unknown): v is GroupId => GROUP_IDS.includes(v as GroupId);

interface Fields { draft: (keyof SettingsDraft)[]; patch: (keyof SettingsPatch)[]; errors: (keyof SettingsErrors)[] }

/** Groups with a «حفظ» button. The others save at once or hold no fields. */
export const GROUP_FIELDS: Partial<Record<GroupId, Fields>> = {
  account: { draft: ['display_name'], patch: ['display_name'], errors: [] },
  location: {
    draft: ['city', 'latitude', 'longitude', 'timezone', 'prayer_method'],
    patch: ['city', 'latitude', 'longitude', 'timezone', 'prayer_method'],
    errors: ['latitude', 'longitude', 'location', 'timezone'],
  },
  day: {
    draft: ['week_start_day', 'bedtime_after_isha_min', 'safety_margin_pct', 'trip_margin_min', 'target_bedtime', 'bedtime_tolerance_min',
      'target_wake_time', 'wake_tolerance_min', 'bedtime_anchored', 'bedtime_prayer', 'bedtime_dir', 'bedtime_offset', 'wake_anchored', 'wake_prayer', 'wake_dir', 'wake_offset'],
    patch: ['week_start_day', 'bedtime_after_isha_min', 'safety_margin_pct', 'trip_margin_min', 'target_bedtime', 'bedtime_tolerance_min',
      'target_wake_time', 'wake_tolerance_min', 'bedtime_prayer', 'bedtime_offset_min', 'wake_prayer', 'wake_offset_min'],
    errors: ['bedtime_after_isha_min', 'safety_margin_pct', 'trip_margin_min', 'target_bedtime', 'bedtime_tolerance_min',
      'target_wake_time', 'wake_tolerance_min', 'bedtime_offset', 'wake_offset'],
  },
};

/** The partial patch of one page: its own columns and nothing else. */
export function groupPatch(group: GroupId, d: SettingsDraft): SettingsPatch {
  const all = draftToPatch(d) as Record<string, unknown>;
  return Object.fromEntries((GROUP_FIELDS[group]?.patch ?? []).map((k) => [k, all[k]])) as SettingsPatch;
}

/** Errors of this page's fields only. */
export function groupErrors(group: GroupId, d: SettingsDraft, opts: { requireLocation: boolean }): SettingsErrors {
  const all = validateSettings(d, opts);
  return Object.fromEntries((GROUP_FIELDS[group]?.errors ?? []).filter((k) => all[k]).map((k) => [k, all[k]]));
}

export const groupDirty = (group: GroupId, d: SettingsDraft, saved: SettingsDraft): boolean =>
  (GROUP_FIELDS[group]?.draft ?? []).some((k) => d[k] !== saved[k]);

export interface LocationNotice { empty: boolean; otherTimezone: boolean }
/** Neutral notice only; nothing is changed by it. `row` is the stored row, if any. */
export function locationNotice(row: Pick<UserSettings, 'latitude' | 'longitude' | 'timezone'> | undefined, deviceTz: string, demo: boolean): LocationNotice {
  return {
    empty: row ? row.latitude == null || row.longitude == null : !demo,
    otherTimezone: !!row && !!row.timezone && row.timezone !== deviceTz,
  };
}

/** The one-line summary under each group name. */
export function groupSummary(group: GroupId, s: UserSettings, extra: { email: string; location: LocationNotice; connection: string }): string {
  const G = strings.groups;
  const join = (parts: (string | null | undefined)[]) => parts.filter(Boolean).join(' · ');
  switch (group) {
    case 'account': return join([s.display_name, extra.email]) || G.noName;
    case 'location': {
      const place = extra.location.empty ? G.noLocation : s.city || (s.latitude != null && s.longitude != null ? `${s.latitude}, ${s.longitude}` : G.noLocation);
      return join([place, PRAYER_METHODS.find((m) => m.value === s.prayer_method)?.label, s.timezone]);
    }
    case 'day': return join([
      G.weekStart(WEEK_START_OPTIONS.find((o) => o.value === s.week_start_day)?.label ?? String(s.week_start_day)),
      G.safety(s.safety_margin_pct),
      s.bedtime_prayer ? G.bedtimeAnchored : s.target_bedtime ? G.bedtimeAt(s.target_bedtime) : G.bedtimeAfterIsha(s.bedtime_after_isha_min),
    ]);
    case 'reminders': return G.fieldMode(!!s.field_mode);
    case 'data': return G.connection(extra.connection);
  }
}
