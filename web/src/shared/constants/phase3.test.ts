import { describe, expect, it } from 'vitest';
import learning from '../../../../contracts/test_vectors/routine_learning.json';
import multiday from '../../../../contracts/test_vectors/routine_multiday.json';
import { daysToMask, learnedShift, maskToDays, routineRunsOn } from './phase3';

describe('phase3 shared helpers', () => {
  it('learnedShift matches every shift case of the vector', () => {
    for (const c of learning.shift_cases) expect(learnedShift(c.deviations), c.name).toBe(c.expected_shift_min);
  });
  it('mask <-> days round trip (ISO: Mon=1 .. Sun=7)', () => {
    expect(daysToMask([7, 1])).toBe(65);
    expect(maskToDays(65)).toEqual([1, 7]);
    expect(daysToMask([1, 2, 3, 4, 5, 6, 7])).toBe(127);
  });
  it('routineRunsOn: mask first, legacy day_of_week when mask is null/0', () => {
    const uni = multiday.routines.find((r) => r.id === 'r-uni')!;
    expect([1, 2, 7].map((d) => routineRunsOn(uni.days_mask, uni.day_of_week, d))).toEqual([true, false, true]);
    const acc = multiday.routines.find((r) => r.id === 'r-acc')!;
    expect(routineRunsOn(acc.days_mask, acc.day_of_week, 6)).toBe(true);
    expect(routineRunsOn(acc.days_mask, acc.day_of_week, 1)).toBe(false);
  });
});
