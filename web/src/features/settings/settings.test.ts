// OWNER: Member 2 — tests for settings draft/validation/export helpers.
import { describe, expect, it } from 'vitest';
import { draftFromSettings, draftToPatch, exportFile, isValidTimezone, validateSettings } from './settingsDraft';
import { defaultSettings } from './useSettings';

describe('settings draft', () => {
  const base = () => draftFromSettings(defaultSettings(), false);
  it('before the first save the location starts empty (user must choose it)', () => {
    expect(base()).toMatchObject({ latitude: '', longitude: '' });
    expect(draftFromSettings({ ...defaultSettings(), latitude: 41.9, longitude: 12.5 }, true)).toMatchObject({ latitude: '41.9', longitude: '12.5' });
  });
  it('requires a location when asked, and validates ranges', () => {
    expect(validateSettings(base(), { requireLocation: true }).location).toBeTruthy();
    expect(validateSettings(base(), { requireLocation: false })).toEqual({});
    expect(validateSettings({ ...base(), latitude: '91', longitude: '10' }, { requireLocation: true }).latitude).toBeTruthy();
    expect(validateSettings({ ...base(), latitude: '10', longitude: '-181' }, { requireLocation: true }).longitude).toBeTruthy();
    expect(validateSettings({ ...base(), latitude: '10', longitude: '' }, { requireLocation: false }).location).toBeTruthy();
    expect(validateSettings({ ...base(), latitude: '48.2', longitude: '16.4' }, { requireLocation: true })).toEqual({});
  });
  it('validates timezone, bedtime and safety margin', () => {
    expect(isValidTimezone('Asia/Riyadh')).toBe(true);
    expect(isValidTimezone('Mars/Base')).toBe(false);
    const e = validateSettings({ ...base(), timezone: 'Nope', bedtime_after_isha_min: '400', safety_margin_pct: '1.5' }, { requireLocation: false });
    expect(Object.keys(e).sort()).toEqual(['bedtime_after_isha_min', 'safety_margin_pct', 'timezone']);
  });
  it('patch converts strings to numbers and blanks to null', () => {
    const p = draftToPatch({ ...base(), display_name: '  هـ ', city: '', latitude: '21.4225', longitude: '39.8262', bedtime_after_isha_min: '60', safety_margin_pct: '15' });
    expect(p).toMatchObject({ display_name: 'هـ', city: null, latitude: 21.4225, longitude: 39.8262, bedtime_after_isha_min: 60, safety_margin_pct: 15 });
    expect(draftToPatch(base())).toMatchObject({ latitude: null, longitude: null });
  });
  it('exportFile names the file by date', () => {
    const f = exportFile({ a: 1 }, new Date(2026, 10, 14));
    expect(f.name).toBe('yawmi-export-2026-11-14.json');
    expect(JSON.parse(f.text)).toEqual({ a: 1 });
  });
});
