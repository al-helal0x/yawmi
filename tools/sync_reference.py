#!/usr/bin/env python3
"""Manager — reference of contracts/sync_v2.md §2. Writes contracts/test_vectors/sync_v2.json.
A device state is {data, dirty, base_rev, write_id, sent, conflict}
(sent = write ids that went out and were never acknowledged); None = no local row."""
import json, pathlib, copy

ROOT = pathlib.Path(__file__).resolve().parent.parent
META = ('rev', 'base_rev', 'write_id', 'updated_at', 'created_at', 'user_id')

def content(row):
    return {k: v for k, v in row.items() if k not in META}

def clean(remote):
    return {'data': content(remote), 'dirty': False, 'base_rev': remote['rev'], 'write_id': None, 'sent': [], 'conflict': None}

def edit(state, data, write_id):
    if state is None:
        return {'data': data, 'dirty': True, 'base_rev': 0, 'write_id': write_id, 'sent': [], 'conflict': None}
    return {**state, 'data': data, 'dirty': True, 'write_id': write_id}

def payload(state):
    """What is sent, or None when nothing may be sent."""
    if state is None or not state['dirty'] or state['conflict'] is not None:
        return None
    return {**state['data'], 'base_rev': state['base_rev'], 'write_id': state['write_id']}

def mark_sent(state):
    """Stored BEFORE the request leaves, so that it survives a lost answer or a closed app."""
    w = state['write_id']
    return {**state, 'sent': state['sent'] + ([] if w in state['sent'] else [w])}

def after_push(state, sent_write_id, server):
    if state['write_id'] == sent_write_id:
        return clean(server)
    return {**state, 'base_rev': server['rev'], 'sent': []}   # edited while the push ran

def on_pull(state, remote):
    if state is None:
        return clean(remote)
    base = state['base_rev']
    if base is not None and remote['rev'] < base:
        return state                                   # an older echo
    if not state['dirty']:
        return clean(remote)
    if base is not None and remote['rev'] == base:
        return state                                   # nothing new on the server
    if content(remote) == state['data'] or (remote['write_id'] is not None and remote['write_id'] == state['write_id']):
        return clean(remote)
    if remote['write_id'] in state['sent']:                     # an earlier write of this device arrived
        return {**state, 'base_rev': remote['rev'], 'sent': [], 'conflict': None}
    return {**state, 'conflict': remote}

def resolve(state, choice, write_id=None):
    remote = state['conflict']
    if choice == 'theirs':
        return clean(remote)
    return {**state, 'base_rev': remote['rev'], 'write_id': write_id, 'sent': [], 'conflict': None}

class Server:
    """The rules of migration 0017 for one row."""
    def __init__(self, row=None):
        self.row = copy.deepcopy(row)
    def upsert(self, p):
        data, base, wid = content(p), p['base_rev'], p['write_id']
        if self.row is None:
            self.row = {**data, 'rev': 1, 'write_id': wid}
        elif wid != self.row['write_id']:
            if base is not None and base != self.row['rev']:
                return None                            # sync_conflict
            self.row = {**data, 'rev': self.row['rev'] + 1, 'write_id': wid}
        return copy.deepcopy(self.row)

def run(initial, steps):
    server = Server(initial)
    dev = {n: (clean(initial) if initial else None) for n in ('A', 'B')}
    flight, trace = {}, []
    for s in steps:
        op, d = s['op'], s['device']
        out = {}
        if op == 'edit':
            dev[d] = edit(dev[d], s['data'], s['write_id'])
        elif op in ('push', 'send'):
            p = payload(dev[d])
            out['sent'] = p
            if p is not None:
                dev[d] = mark_sent(dev[d])
                got = server.upsert(p)
                if got is None:
                    dev[d] = on_pull(dev[d], copy.deepcopy(server.row))
                    out['refused'] = True
                elif op == 'push':
                    dev[d] = after_push(dev[d], p['write_id'], got)
                elif s.get('reply') == 'later':
                    flight[d] = (p['write_id'], got)    # answer still on the way; 'lost' = never arrives
        elif op == 'reply':
            wid, got = flight.pop(d)
            dev[d] = after_push(dev[d], wid, got)
        elif op == 'pull':
            dev[d] = on_pull(dev[d], copy.deepcopy(server.row))
        elif op == 'resolve':
            dev[d] = resolve(dev[d], s['choice'], s.get('write_id'))
        trace.append({**s, **out, 'state': copy.deepcopy(dev[d])})
    return {'initial': initial, 'steps': trace, 'server': server.row}

def build():
    base = {'id': 'r1', 'title': 'old', 'minutes': 30, 'deleted_at': None, 'rev': 1, 'write_id': None}
    d = lambda **kw: {'id': 'r1', 'title': 'old', 'minutes': 30, 'deleted_at': None, **kw}
    E = lambda dev, w, **kw: {'op': 'edit', 'device': dev, 'data': d(**kw), 'write_id': w}
    P = lambda dev: {'op': 'push', 'device': dev}
    G = lambda dev: {'op': 'pull', 'device': dev}
    L = lambda dev, reply='lost': {'op': 'send', 'device': dev, 'reply': reply}
    R = lambda dev, c, w=None: {'op': 'resolve', 'device': dev, 'choice': c, 'write_id': w}
    both = [E('A', 'a1', title='phone'), E('B', 'b1', minutes=45), P('B'), P('A')]
    cases = [
        ('one device', base, [E('A', 'a1', title='x'), P('A'), G('A'), E('A', 'a2', title='y'), P('A')]),
        ('stale offline edit is refused', base, both),
        ('a conflicted row is not sent again', base, both + [P('A'), E('A', 'a2', title='phone 2'), P('A')]),
        ('keep mine', base, both + [R('A', 'mine', 'a2'), P('A'), G('B')]),
        ('keep theirs', base, both + [R('A', 'theirs'), P('A')]),
        ('pull before push also conflicts', base, [E('A', 'a1', title='phone'), E('B', 'b1', minutes=45), P('B'), G('A'), P('A')]),
        ('answer lost, then resent', base, [E('A', 'a1', title='x'), L('A'), P('A')]),
        ('answer lost, edited again: no conflict', base, [E('A', 'a1', title='x'), L('A'), E('A', 'a2', title='y'), P('A'), P('A')]),
        ('answer lost, then pulled', base, [E('A', 'a1', title='x'), L('A'), G('A')]),
        ('edited while the push ran', base, [E('A', 'a1', title='x'), L('A', 'later'), E('A', 'a2', title='y'), {'op': 'reply', 'device': 'A'}, P('A')]),
        ('delete against edit', base, [E('A', 'a1', deleted_at='2026-12-27T10:00:00.000Z'), E('B', 'b1', title='web'), P('B'), P('A')]),
        ('both made the same change', base, [E('A', 'a1', title='same'), E('B', 'b1', title='same'), P('B'), G('A'), P('A')]),
        ('new row, answer lost', None, [E('A', 'a1', title='new'), L('A'), P('A')]),
        ('new row, answer lost, edited again', None, [E('A', 'a1', title='new'), L('A'), E('A', 'a2', title='newer'), P('A'), P('A')]),
    ]
    return [{'name': n, **run(i, s)} for n, i, s in cases]

if __name__ == '__main__':
    out = ROOT / 'contracts/test_vectors/sync_v2.json'
    text = json.dumps(build(), ensure_ascii=False, separators=(',', ':')) + '\n'
    # A Windows checkout holds CRLF: rewrite only when the content itself differs, or git shows the file as modified.
    if not out.exists() or out.read_text(encoding='utf-8') != text:
        out.write_text(text, encoding='utf-8', newline='\n')
    print('wrote', out.name, out.stat().st_size)
