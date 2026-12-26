import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/late_shift.json';
import { lateShift, type LateBlock } from './lateShift';

const blk = (id: string, start: number, end: number, fixed = false, status = 'planned'): LateBlock => ({ id, start, end, fixed, status });

describe('late_shift.json', () => {
  for (const c of vec.cases) {
    it(c.name, () => {
      expect(lateShift(c.blocks, c.now, c.delay)).toEqual({ changes: c.expect.changes, noFit: c.expect.no_fit });
    });
  }
});

describe('lateShift — edges', () => {
  it('does not depend on input order and does not mutate the input', () => {
    const blocks = [blk('b', 660, 720), blk('a', 600, 660)];
    const copy = structuredClone(blocks);
    expect(lateShift(blocks, 610, 15).changes).toEqual([{ id: 'a', start: 615, end: 675 }, { id: 'b', start: 675, end: 735 }]);
    expect(blocks).toEqual(copy);
  });
  it('a block ending exactly now is past', () => {
    expect(lateShift([blk('a', 600, 660)], 660, 15)).toEqual({ changes: [], noFit: [] });
  });
  it('exactly 10 minutes left still fits, 9 does not', () => {
    const blocks = [blk('a', 600, 640), blk('w', 640, 670, true)];
    expect(lateShift(blocks, 600, 30)).toEqual({ changes: [{ id: 'a', start: 630, end: 640 }], noFit: [] });
    expect(lateShift(blocks, 600, 31)).toEqual({ changes: [], noFit: ['a'] });
  });
  it('a block never goes past the end of the day', () => {
    expect(lateShift([blk('a', 1380, 1430)], 1380, 30).changes).toEqual([{ id: 'a', start: 1410, end: 1440 }]);
  });
});
