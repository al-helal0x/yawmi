import { describe, expect, it } from 'vitest';
import vectors from '../../../../contracts/test_vectors/day_dial.json';
import { dialSegments, dialStart } from './dialGeometry';

describe('day dial (contracts/day_dial.md)', () => {
  for (const c of vectors.cases) {
    it(c.name, () => {
      const day = c.now.slice(0, 10);
      const items = c.items.map(([s, e]) => ({ start: new Date(`${day}T${s}`).toISOString(), end: new Date(`${day}T${e}`).toISOString(), title: '', kind: 'other' }));
      const now = new Date(c.now);
      expect(dialSegments(items, dialStart(items, now, now)).map((x) => [x.from, x.to])).toEqual(c.segments);
    });
  }
});
