import { describe, expect, it } from 'vitest';
import { GROUP_FIELDS, GROUP_IDS, groupDirty, groupErrors, groupPatch, groupSummary, locationNotice, type GroupId } from './groups';
import { draftFromSettings, draftToPatch } from './settingsDraft';
import { defaultSettings } from './useSettings';

const base = () => draftFromSettings({ ...defaultSettings(), display_name: 'سالم' }, true);
const WITH_SAVE: GroupId[] = ['account', 'location', 'day'];

describe('each page writes its own fields only', () => {
  it.each([
    ['account', ['display_name']],
    ['location', ['city', 'latitude', 'longitude', 'prayer_method', 'timezone']],
    ['day', ['bedtime_after_isha_min', 'bedtime_offset_min', 'bedtime_prayer', 'bedtime_tolerance_min', 'safety_margin_pct', 'target_bedtime',
      'target_wake_time', 'trip_margin_min', 'wake_offset_min', 'wake_prayer', 'wake_tolerance_min', 'week_start_day']],
  ] as [GroupId, string[]][])('%s', (group, keys) => expect(Object.keys(groupPatch(group, base())).sort()).toEqual(keys));

  it('the pages together cover the old single form, with no column twice', () => {
    const all = WITH_SAVE.flatMap((g) => GROUP_FIELDS[g]!.patch as string[]);
    expect(new Set(all).size).toBe(all.length);
    expect(all.sort()).toEqual(Object.keys(draftToPatch(base())).sort());
  });

  it('pages without a save button write nothing', () => {
    for (const g of GROUP_IDS.filter((x) => !WITH_SAVE.includes(x))) expect(groupPatch(g, base())).toEqual({});
  });
});

describe('each page checks its own fields only', () => {
  const broken = { ...base(), timezone: 'Nope', safety_margin_pct: '200' };
  it('ignores errors of other pages', () => {
    expect(Object.keys(groupErrors('account', broken, { requireLocation: true }))).toEqual([]);
    expect(Object.keys(groupErrors('location', broken, { requireLocation: false }))).toEqual(['timezone']);
    expect(Object.keys(groupErrors('day', broken, { requireLocation: true }))).toEqual(['safety_margin_pct']);
  });
  it('is dirty only for its own fields', () => {
    const d = { ...base(), city: 'x' };
    expect(groupDirty('location', d, base())).toBe(true);
    expect(groupDirty('day', d, base())).toBe(false);
  });
});

describe('notice and summaries', () => {
  const row = { latitude: 1, longitude: 2, timezone: 'Asia/Riyadh' };
  it('flags an empty location and another timezone', () => {
    expect(locationNotice(row, 'Asia/Riyadh', false)).toEqual({ empty: false, otherTimezone: false });
    expect(locationNotice({ ...row, latitude: null }, 'Europe/Berlin', false)).toEqual({ empty: true, otherTimezone: true });
    expect(locationNotice(undefined, 'Europe/Berlin', false).empty).toBe(true);
    expect(locationNotice(undefined, 'Europe/Berlin', true).empty).toBe(false);
  });
  it('every group has a summary', () => {
    const extra = { email: '', location: { empty: false, otherTimezone: false }, connection: 'متصل' };
    for (const g of GROUP_IDS) expect(groupSummary(g, defaultSettings(), extra)).toBeTruthy();
  });
});
