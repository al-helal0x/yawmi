import { describe, expect, it } from 'vitest';
import { dayLabel } from './dayLabel';

describe('dayLabel', () => {
  // 2027-01-02 is a Saturday
  const today = '2027-01-02';
  it('names the weekday inside the coming week', () => {
    expect(dayLabel('2027-01-06', today)).toBe('الأربعاء');
    expect(dayLabel('2027-01-08', today)).toBe('الجمعة');
  });
  it('writes the date from seven days on, so a weekday is never ambiguous', () => {
    expect(dayLabel('2027-01-09', today)).toContain('يناير');
  });
  it('adds the year when it differs', () => {
    const other = dayLabel('2028-01-09', today);
    expect(other).not.toBe(dayLabel('2027-01-09', today));
  });
});
