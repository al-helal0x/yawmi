import { describe, expect, it } from 'vitest';
import vectors from '../../../../contracts/test_vectors/sync_v2.json';
import { afterPush, edit, markSent, onPull, payload, resolve, type Row, type SyncState } from './syncV2';

describe('a row without a write id', () => {
  it('null never matches null: the unsent edit is kept as a conflict', () => {
    const state: SyncState = { data: { id: 'r1', title: 'mine' }, dirty: true, base_rev: null, write_id: null, sent: [], conflict: null };
    expect(onPull(state, { id: 'r1', title: 'theirs', rev: 2, write_id: null }).conflict).not.toBeNull();
  });
});

describe('sync_v2 vectors (device functions)', () => {
  for (const v of vectors as any[]) {
    it(v.name, () => {
      // replay each device step; what the server answered is taken from the vector
      const dev: Record<string, SyncState | null> = {};
      for (const n of ['A', 'B']) dev[n] = v.initial ? onPull(null, v.initial) : null;
      let server: Row | null = v.initial;
      const flight: Record<string, [string, Row]> = {};
      for (const s of v.steps) {
        const d: string = s.device;
        if (s.op === 'edit') dev[d] = edit(dev[d], s.data, s.write_id);
        else if (s.op === 'push' || s.op === 'send') {
          const p = payload(dev[d]);
          expect(p).toEqual(s.sent);
          if (p) {
            dev[d] = markSent(dev[d]!);
            if (s.refused) dev[d] = onPull(dev[d], server!);
            else {
              const { base_rev: _b, ...data } = p;
              if (!server || server.write_id !== p.write_id) server = { ...data, rev: server ? (server.rev as number) + 1 : 1 };
              if (s.op === 'push') dev[d] = afterPush(dev[d]!, p.write_id as string, server);
              else if (s.reply === 'later') flight[d] = [p.write_id as string, server];
            }
          }
        } else if (s.op === 'reply') dev[d] = afterPush(dev[d]!, flight[d][0], flight[d][1]);
        else if (s.op === 'pull') dev[d] = onPull(dev[d], server!);
        else dev[d] = resolve(dev[d]!, s.choice, s.write_id ?? undefined);
        expect(dev[d]).toEqual(s.state);
      }
      expect(server).toEqual(v.server);
    });
  }
});
