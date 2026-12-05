// OWNER: Member 2 (half B2) — Settings → sleep: fixed time or «prayer + offset» (rule S) and the default trip margin (rule M).
import { describe, expect, it } from 'vitest';
import { defaultSettings } from './useSettings';
import { draftFromSettings, draftToPatch, validateSettings } from './settingsDraft';

const base = () => draftFromSettings(defaultSettings(), false);
const ok = (d: ReturnType<typeof base>) => validateSettings(d, { requireLocation: false });

describe('anchored sleep / wake (contract §6)', () => {
  it('defaults: fixed (no prayer), margin 15', () => {
    expect(base()).toMatchObject({ bedtime_anchored: false, wake_anchored: false, trip_margin_min: '15' });
    expect(draftToPatch(base())).toMatchObject({ bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null, wake_offset_min: 0, trip_margin_min: 15 });
  });
  it('loads a stored anchor: prayer + signed offset → direction + minutes', () => {
    const d = draftFromSettings({ ...defaultSettings(), bedtime_prayer: 'isha', bedtime_offset_min: 90, wake_prayer: 'fajr', wake_offset_min: -20 }, true);
    expect(d).toMatchObject({ bedtime_anchored: true, bedtime_prayer: 'isha', bedtime_dir: 'after', bedtime_offset: '90', wake_anchored: true, wake_prayer: 'fajr', wake_dir: 'before', wake_offset: '20' });
  });
  it('patch: anchored writes prayer + signed offset (isha+90, fajr−20)', () => {
    const p = draftToPatch({ ...base(), bedtime_anchored: true, bedtime_prayer: 'isha', bedtime_dir: 'after', bedtime_offset: '90', wake_anchored: true, wake_prayer: 'fajr', wake_dir: 'before', wake_offset: '20' });
    expect(p).toMatchObject({ bedtime_prayer: 'isha', bedtime_offset_min: 90, wake_prayer: 'fajr', wake_offset_min: -20 });
  });
  it('patch: switching back to fixed nulls the prayer and zeroes the offset; the fixed time is kept', () => {
    const p = draftToPatch({ ...base(), target_bedtime: '22:30', bedtime_anchored: false, bedtime_prayer: 'isha', bedtime_offset: '90' });
    expect(p).toMatchObject({ bedtime_prayer: null, bedtime_offset_min: 0, target_bedtime: '22:30' });
  });
  it('anchoring keeps the stored fixed time (the vector keeps target_* next to an anchor)', () => {
    const p = draftToPatch({ ...base(), target_bedtime: '22:30', target_wake_time: '05:30', bedtime_anchored: true, wake_anchored: true });
    expect(p).toMatchObject({ target_bedtime: '22:30', target_wake_time: '05:30' });
  });
  it('offset: integer 0..720 (DB check ±720); only checked while anchored', () => {
    for (const bad of ['', '-5', '721', '1.5', 'x']) {
      expect(ok({ ...base(), bedtime_anchored: true, bedtime_offset: bad }).bedtime_offset).toBeTruthy();
      expect(ok({ ...base(), wake_anchored: true, wake_offset: bad }).wake_offset).toBeTruthy();
      expect(ok({ ...base(), bedtime_offset: bad }).bedtime_offset).toBeUndefined();
    }
    expect(ok({ ...base(), bedtime_anchored: true, bedtime_offset: '720', wake_anchored: true, wake_offset: '0' })).toEqual({});
  });
  it('an invalid hidden fixed time does not block saving while anchored', () => {
    expect(ok({ ...base(), target_bedtime: '99:99', bedtime_anchored: true }).target_bedtime).toBeUndefined();
    expect(ok({ ...base(), target_bedtime: '99:99' }).target_bedtime).toBeTruthy();
  });
});

describe('trip margin (rule M, DB check 0..60)', () => {
  it('validates integer 0..60', () => {
    for (const bad of ['', '-1', '61', '2.5', 'x']) expect(ok({ ...base(), trip_margin_min: bad }).trip_margin_min).toBeTruthy();
    for (const good of ['0', '15', '60']) expect(ok({ ...base(), trip_margin_min: good })).toEqual({});
  });
  it('patch carries the number; a stored value loads as text', () => {
    expect(draftToPatch({ ...base(), trip_margin_min: '25' })).toMatchObject({ trip_margin_min: 25 });
    expect(draftFromSettings({ ...defaultSettings(), trip_margin_min: 0 }, true).trip_margin_min).toBe('0');
  });
});
