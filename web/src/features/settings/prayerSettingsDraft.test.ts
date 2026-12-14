// OWNER: Member 2 — prayer settings form logic (contract §8.2).
import { describe, expect, it } from 'vitest';
import { DEFAULT_PRAYER_SETTINGS } from '@/shared/constants/phase4';
import {
  addOverride, BOUNDS, draftFromStored, draftToStored, overridesComplete, parseBounded, patchOverride, removeOverride,
  setEnabled, setVenueTime, switchValue, toggleDay, togglePrayer,
} from './prayerSettingsDraft';

describe('switch', () => {
  it('on writes the full defaults, off writes null', () => {
    expect(switchValue(true)).toEqual(DEFAULT_PRAYER_SETTINGS);
    expect(switchValue(false)).toBeNull();
  });
});

describe('conversion', () => {
  it('fills a partial object and round-trips', () => {
    const d = draftFromStored({ venues: { home: { prep_min: 9 } }, enabled: { fajr: false } });
    expect(d.venues.home).toEqual({ ...DEFAULT_PRAYER_SETTINGS.venues.home, prep_min: 9 });
    expect([d.enabled.fajr, d.enabled.isha]).toEqual([false, true]);
    expect(draftFromStored(draftToStored(d))).toEqual(d);
  });
  it('never mutates the defaults', () => {
    const d = draftFromStored(null);
    d.venues.home.prep_min = 50;
    setVenueTime(d, 'home', 'walk_min', 7);
    setEnabled(d, 'fajr', false);
    expect(DEFAULT_PRAYER_SETTINGS.venues.home).toEqual({ prep_min: 4, walk_min: 0, prayer_min: 10, return_min: 0 });
    expect(DEFAULT_PRAYER_SETTINGS.enabled.fajr).toBe(true);
  });
});

describe('bounds', () => {
  it.each(Object.entries(BOUNDS))('%s accepts its edges only', (_, b) => {
    expect(parseBounded(String(b.min), b, 5)).toEqual({ value: b.min, hint: null });
    expect(parseBounded(String(b.max), b, 5)).toEqual({ value: b.max, hint: null });
    for (const bad of [String(b.max + 1), String(b.min - 1), '', 'abc', '2.5', '1e1']) {
      expect(parseBounded(bad, b, 5)).toEqual({ value: 5, hint: `أدخل رقماً بين ${b.min} و${b.max}` });
    }
  });
});

describe('venue overrides', () => {
  it('adds, edits, validates and removes rows', () => {
    let d = addOverride(draftFromStored(null));
    expect(overridesComplete(d)).toBe(false);
    d = patchOverride(d, 0, { days: toggleDay([3], 1), prayers: togglePrayer(['isha'], 'dhuhr') });
    expect(d.venue_overrides[0]).toEqual({ days: [1, 3], prayers: ['dhuhr', 'isha'], venue: 'mosque_campus' });
    expect(overridesComplete(d)).toBe(true);
    expect([toggleDay([1, 3], 1), togglePrayer(['dhuhr', 'isha'], 'isha')]).toEqual([[3], ['dhuhr']]);
    expect(removeOverride(d, 0).venue_overrides).toEqual([]);
  });
});
