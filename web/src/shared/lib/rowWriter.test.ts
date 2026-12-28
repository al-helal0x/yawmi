import { describe, expect, it } from 'vitest';
import { createRowWriter, type Server } from './rowWriter';
import type { Row } from './syncV2';

/** The rules of migration 0017, in memory. `lose` drops the next answer after storing. */
function fake(initial: Row[] = []) {
  const rows = new Map(initial.map((r) => [r.id as string, { ...r }]));
  const ctl = { lose: false, sent: [] as Row[] };
  const store = (id: string, p: Row) => {
    ctl.sent.push(p);
    const old = rows.get(id);
    const { base_rev, ...data } = p;
    if (old && base_rev != null) {
      if (p.write_id === old.write_id) return { ...old };
      if (base_rev !== old.rev) throw { code: 'PT409', message: 'sync_conflict' };
    }
    const row = { ...old, ...data, id, rev: old ? (old.rev as number) + 1 : 1 };
    rows.set(id, row);
    if (ctl.lose) { ctl.lose = false; throw new Error('network'); }
    return { ...row };
  };
  const server: Server = {
    upsert: async (_t, row) => store(row.id as string, row),
    update: async (_t, id, patch) => store(id, patch),
    get: async (_t, id) => { const r = rows.get(id); return r ? { ...r } : null; },
  };
  return { server, rows, ctl };
}
const memory = () => { const m = new Map<string, string>(); return { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => { m.set(k, v); } }; };
let n = 0;
const make = (server: Server, storage = memory()) => createRowWriter(server, storage, () => `w${++n}`);
const old = { id: 'r1', title: 'old', minutes: 30, deleted_at: null, rev: 1, write_id: null };
const other = (rows: Map<string, Row>, patch: Row) => { const r = rows.get('r1')!; rows.set('r1', { ...r, ...patch, rev: (r.rev as number) + 1, write_id: 'phone' }); };

describe('row writer', () => {
  it('two quick saves from the same screen are not a conflict', async () => {
    const f = fake([old]); const w = make(f.server);
    const a = w.prepare('ideas', { id: 'r1', title: 'a' }, 'update', old);
    const b = w.prepare('ideas', { id: 'r1', title: 'b' }, 'update', old);
    await Promise.all([w.run(a), w.run(b)]);
    expect(f.rows.get('r1')).toMatchObject({ title: 'b', rev: 3 });
    expect(w.conflicts()).toEqual([]);
  });

  it('a stale save keeps both values, survives a reload, and «mine» applies only my fields', async () => {
    const f = fake([old]); const storage = memory(); const w = make(f.server, storage);
    const intent = w.prepare('ideas', { id: 'r1', title: 'web', rev: 1 }, 'update');
    other(f.rows, { title: 'phone', minutes: 45 });
    await w.run(intent);
    expect(f.rows.get('r1')!.title).toBe('phone');
    const again = make(f.server, storage);
    expect(again.conflicts()).toMatchObject([{ id: 'r1', data: { title: 'web' }, conflict: { title: 'phone' } }]);
    await again.resolveConflict('ideas', 'r1', 'mine');
    expect(f.rows.get('r1')).toMatchObject({ title: 'web', minutes: 45, rev: 3 });
    expect(again.conflicts()).toEqual([]);
  });

  it('a conflicted row is not sent; «theirs» writes nothing', async () => {
    const f = fake([old]); const w = make(f.server);
    const intent = w.prepare('ideas', { id: 'r1', title: 'web' }, 'update', old);
    other(f.rows, { title: 'phone' });
    await w.run(intent);
    const before = f.ctl.sent.length;
    await w.run(w.prepare('ideas', { id: 'r1', title: 'web 2' }, 'update', old));
    expect(f.ctl.sent.length).toBe(before);
    expect(w.conflicts()[0].data.title).toBe('web 2');
    await w.resolveConflict('ideas', 'r1', 'theirs');
    expect(f.rows.get('r1')!.title).toBe('phone');
    expect(w.conflicts()).toEqual([]);
  });

  it('answer lost, edited again: no conflict', async () => {
    const f = fake([old]); const w = make(f.server);
    f.ctl.lose = true;
    await expect(w.run(w.prepare('ideas', { id: 'r1', title: 'x' }, 'update', old))).rejects.toThrow('network');
    await w.run(w.prepare('ideas', { id: 'r1', title: 'y' }, 'update', old));
    expect(f.rows.get('r1')!.title).toBe('y');
    expect(w.conflicts()).toEqual([]);
  });

  it('every save gets its own write id, even from a row that carries one', async () => {
    const f = fake([{ ...old, write_id: 'stored' }]); const w = make(f.server);
    await w.run(w.prepare('ideas', { ...old, write_id: 'stored', title: 'new' }, 'upsert'));
    expect(f.ctl.sent[0].write_id).not.toBe('stored');
    expect(f.rows.get('r1')!.title).toBe('new');
  });

  it('delete against an edit is a conflict; an import overwrites', async () => {
    const f = fake([old]); const w = make(f.server);
    const del = w.prepare('ideas', { id: 'r1', deleted_at: '2026-12-28T10:00:00Z' }, 'update', old);
    other(f.rows, { title: 'phone' });
    await w.run(del);
    expect(f.rows.get('r1')!.deleted_at).toBeNull();
    expect(w.conflicts().length).toBe(1);
    await w.run(w.prepare('ideas', { id: 'r1', title: 'backup' }, 'upsert', old, true));
    expect(f.rows.get('r1')!.title).toBe('backup');
    expect(w.conflicts()).toEqual([]);
  });
});
