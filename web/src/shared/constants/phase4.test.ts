import { describe, expect, it } from 'vitest';
import blocks from '../../../../contracts/test_vectors/prayer_blocks.json';
import calibration from '../../../../contracts/test_vectors/prayer_calibration.json';
import { DEFAULT_PRAYER_SETTINGS, medianHalfUp, mergedPrayerSettings, venueFor } from './phase4';

describe('phase4 shared helpers', () => {
  it('defaults equal the ones printed in the vectors', () => {
    expect(DEFAULT_PRAYER_SETTINGS).toEqual(blocks.defaults);
    expect(DEFAULT_PRAYER_SETTINGS).toEqual(calibration.defaults);
  });
  it('merges per section over the defaults', () => {
    const m = mergedPrayerSettings({ venues: { mosque_home: { walk_min: 9 } }, iqama_offset_min: { fajr: 25 } });
    expect(m.venues.mosque_home).toEqual({ prep_min: 5, walk_min: 9, prayer_min: 12, return_min: 8 });
    expect(m.iqama_offset_min).toEqual({ fajr: 25, dhuhr: 20, asr: 20, maghrib: 10, isha: 10 });
    expect(mergedPrayerSettings(null)).toEqual(DEFAULT_PRAYER_SETTINGS);
  });
  it('venueFor: later overrides win, default mosque_home', () => {
    const ps = mergedPrayerSettings({ venue_overrides: [
      { days: [1], prayers: ['dhuhr', 'asr'], venue: 'mosque_campus' }, { days: [1], prayers: ['asr'], venue: 'mosque_travel' }] });
    expect(venueFor(1, 'dhuhr', ps)).toBe('mosque_campus');
    expect(venueFor(1, 'asr', ps)).toBe('mosque_travel');
    expect(venueFor(2, 'dhuhr', ps)).toBe('mosque_home');
  });
  it('medianHalfUp matches the calibration vector rule', () => {
    expect(medianHalfUp([7, 8, 8, 9, 10, 12])).toBe(9);
    expect(medianHalfUp([5, 6])).toBe(6);
    expect(medianHalfUp([3, 1, 2])).toBe(2);
    const w = calibration.expected.suggestions[0];
    expect(medianHalfUp(calibration.observations.filter((o) => o.kind === 'walk' && o.venue === 'mosque_home' && o.minutes <= 60).map((o) => o.minutes))).toBe(w.median);
  });
});
