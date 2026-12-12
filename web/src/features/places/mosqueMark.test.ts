import { describe, expect, it } from 'vitest';
import type { Place } from '@/shared/types/entities';
import { MIN_GAP_MIN as FROM_GOALS } from '../goals/suggest';
import { MIN_GAP_MIN as FROM_REPORTS } from '../reports/ledger';
import { MIN_GAP_MIN } from '@/shared/constants/phase4';
import { PLACE_FIELDS, placePayload } from './hooks';
import { MOSQUE_OPTIONS, mosqueFromSelect, mosqueToSelect } from './mosqueMark';
import { PlaceKindValues } from '@/shared/types/enums';

const place = (over: Partial<Place> = {}): Place => ({ id: 'p1', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, name: 'مسجد', kind: 'other', latitude: 24.7, longitude: 46.6, radius_m: 150, note: null, prayer_venue: null, ...over });

describe('mosque mark', () => {
  it('saves each mark and reads it back', () => {
    for (const v of ['mosque_home', 'mosque_campus', 'mosque_travel'] as const) {
      const row = { ...placePayload(place()), prayer_venue: mosqueFromSelect(v) };
      expect(row.prayer_venue).toBe(v);
      expect(mosqueToSelect(row.prayer_venue)).toBe(v);
    }
  });
  it('"no mark" writes null and returns a marked place to null', () => {
    const marked = place({ prayer_venue: 'mosque_campus' });
    expect(mosqueToSelect(marked.prayer_venue)).toBe('mosque_campus');
    const row = { ...placePayload(marked), prayer_venue: mosqueFromSelect('') };
    expect(row.prayer_venue).toBeNull();
    expect(mosqueToSelect(null)).toBe('');
    expect(mosqueFromSelect('bogus')).toBeNull();
  });
  it('is stored on the place row and does not touch kind', () => {
    expect(PLACE_FIELDS).toContain('prayer_venue');
    const p = placePayload(place({ kind: 'university', prayer_venue: 'mosque_home' }));
    expect(p.kind).toBe('university');
    expect(p.prayer_venue).toBe('mosque_home');
    expect(PlaceKindValues).not.toContain('mosque' as never);
  });
  it('has four options with Arabic labels', () => {
    expect(MOSQUE_OPTIONS.map((o) => o.value)).toEqual(['', 'mosque_home', 'mosque_campus', 'mosque_travel']);
    expect(MOSQUE_OPTIONS.every((o) => /[؀-ۿ]/.test(o.label))).toBe(true);
  });
});

describe('shared MIN_GAP_MIN', () => {
  it('is 15 and re-exported unchanged', () => {
    expect(MIN_GAP_MIN).toBe(15);
    expect(FROM_GOALS).toBe(15);
    expect(FROM_REPORTS).toBe(15);
  });
});
