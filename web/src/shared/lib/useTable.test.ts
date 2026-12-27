import { describe, expect, it } from 'vitest';
import { fetchAll } from './useTable';

const pageOf = (total: number) => (from: number, to: number) =>
  Promise.resolve({ data: Array.from({ length: total }, (_, i) => i).slice(from, to + 1), error: null });

describe('fetchAll', () => {
  it('reads every page past the server limit', async () => {
    for (const total of [0, 999, 1000, 2500]) expect((await fetchAll(pageOf(total))).length).toBe(total);
  });
});
