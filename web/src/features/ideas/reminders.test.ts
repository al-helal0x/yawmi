import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/task_reminders.json';
import { normalizeGroup, reminderId, reminderInstants, sanitizeBefore, type MomentKind } from './reminders';

describe('task_reminders.json — reminderInstants', () => {
  for (const c of vec.reminders) {
    it(c.name, () => {
      expect(reminderInstants({ ...c, kind: c.kind as MomentKind })).toEqual(c.instants);
    });
  }
});
describe('task_reminders.json — normalizeGroup', () => {
  for (const g of vec.groups) it(g.name, () => { expect(normalizeGroup(g.group)).toBe(g.normalized); });
});
describe('sanitizeBefore', () => {
  it('constants match the vector', () => {
    expect(vec.constants).toEqual({ default_allday_reminder_min: 540, before_min: 1, before_max: 43200, before_count: 5 });
  });
  it('keeps 1..43200, unique, 5 largest, descending', () => {
    expect(sanitizeBefore([0, -5, 50000, 60, 60, 120, 240, 480, 960, 1440])).toEqual([1440, 960, 480, 240, 120]);
    expect(sanitizeBefore([1, 43200])).toEqual([43200, 1]);
    expect(sanitizeBefore(null)).toEqual([]);
    expect(sanitizeBefore([1.5, NaN])).toEqual([]);
  });
  it('notification id', () => { expect(reminderId('abc', 60)).toBe('abc:r60'); expect(reminderId('abc', 0)).toBe('abc:r0'); });
});
