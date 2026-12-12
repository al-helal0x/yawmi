// OWNER: Member 2 — Phase 4 optional backup columns: user_settings.prayer_settings, places.prayer_venue.
import { describe, expect, it } from 'vitest';
import { sanitizeRow } from './planImport';

const base = { id: '11111111-1111-4111-8111-111111111111', updated_at: '2026-12-01T00:00:00Z' };
const place = { ...base, name: 'المسجد', latitude: 1, longitude: 2 };

describe('phase 4 backup columns', () => {
  it('keeps an object, {} and null as they are (null and {} differ)', () => {
    for (const v of [{ enabled: { fajr: false } }, {}, null]) {
      expect(sanitizeRow('user_settings', { ...base, prayer_settings: v }, [])?.prayer_settings).toEqual(v);
    }
    expect(sanitizeRow('places', { ...place, prayer_venue: 'mosque_campus' }, [])?.prayer_venue).toBe('mosque_campus');
  });
  it('accepts old rows without the columns', () => {
    expect(sanitizeRow('user_settings', base, [])).not.toBeNull();
    expect(sanitizeRow('places', place, [])).not.toBeNull();
  });
  it('rejects values the database would refuse', () => {
    expect(sanitizeRow('user_settings', { ...base, prayer_settings: [] }, [])).toBeNull();
    expect(sanitizeRow('places', { ...place, prayer_venue: 'home' }, [])).toBeNull();
  });
});
