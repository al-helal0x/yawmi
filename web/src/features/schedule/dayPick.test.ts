import { describe, expect, it } from 'vitest';
import { dayKey, pickDay, selectedDay } from './dayPick';

const today = '2026-12-31';

describe('day of the tasks card (today_v2 §4)', () => {
  it('follows today until another day is picked', () => {
    expect(selectedDay(null, today)).toBe(today);
    expect(selectedDay('2027-01-03', today)).toBe('2027-01-03');
  });
  it('returns to today when midnight passes the picked day', () => {
    expect(selectedDay('2027-01-01', '2027-01-02')).toBe('2027-01-02');
  });
  it('highlights tomorrow however it was reached, across the year end', () => {
    expect(dayKey(today, today)).toBe('today');
    expect(dayKey('2027-01-01', today)).toBe('tomorrow');
    expect(dayKey('2027-01-02', today)).toBe('other');
  });
  it('never picks a past or invalid day', () => {
    expect(pickDay('2027-01-03', '2026-12-30', today)).toBe('2027-01-03');
    expect(pickDay(null, '', today)).toBeNull();
    expect(pickDay(null, '2027-02-30', today)).toBeNull();
    expect(pickDay('2027-01-03', today, today)).toBeNull();
  });
});
