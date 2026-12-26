import { describe, expect, it } from 'vitest';
import { dateParam } from './dateParam';
import { withoutNew } from './openOnNew';

const TODAY = '2026-12-30';
const read = (q: string) => dateParam(new URLSearchParams(q), TODAY);

describe('?date=D on the tasks page', () => {
  it('a valid date: today or later', () => {
    for (const d of [TODAY, '2026-12-31', '2027-01-04', '2028-02-29']) expect(read(`new=1&date=${d}`)).toBe(d);
  });
  it('an invalid date is ignored', () => {
    for (const d of ['', 'غدا', '2027-1-4', '04-01-2027', '2027-13-01', '2027-02-30', '2027-02-29', '2027-01-00', '2027-01-04T10:00', ' 2027-01-04'])
      expect(read(`date=${encodeURIComponent(d)}`)).toBeNull();
  });
  it('a past date is ignored', () => {
    for (const d of ['2026-12-29', '2025-12-31']) expect(read(`new=1&date=${d}`)).toBeNull();
  });
  it('no date: nothing', () => {
    expect(read('new=1')).toBeNull();
    expect(read('')).toBeNull();
  });
  it('the date stays after useOpenOnNew removes new', () => {
    expect(dateParam(withoutNew(new URLSearchParams('new=1&date=2027-01-04'))!, TODAY)).toBe('2027-01-04');
  });
});
