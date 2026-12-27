#!/usr/bin/env python3
"""Manager — reference of contracts/hifz_daily.md §2. Writes contracts/test_vectors/hifz.json.
Vectors hold references and counts only: no Quran text."""
import json, pathlib, datetime
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
ROWS = json.loads((ROOT / 'contracts/quran_positions.json').read_text('utf-8'))['rows']
POS = {(r[0], r[1]): r for r in ROWS}
ORDER = [(r[0], r[1]) for r in ROWS]
PAGE_TOTAL = Counter(r[2] for r in ROWS)
LEVELS = {'solid': 8, 'medium': 6, 'weak': 3}

def load_text():
    out = {}
    for line in (ROOT / 'web/public/quran/quran-uthmani.txt').read_text('utf-8-sig').splitlines():
        p = line.split('|')
        if len(p) == 3 and p[0].isdigit():
            out[(int(p[0]), int(p[1]))] = p[2]
    return out

def selection_parts(kind, ids):
    """Segments of the chosen surahs or juz, in mushaf order; touching choices are one run."""
    col = 0 if kind == 'surah' else 3
    wanted = set(ids)
    out, open_run = [], False
    for r in ROWS:
        if r[col] not in wanted:
            open_run = False
            continue
        last = out[-1] if open_run else None
        if last and last['page'] == r[2] and last['surah'] == r[0]:
            last['ayah_to'] = r[1]
        else:
            out.append({'surah': r[0], 'page': r[2], 'ayah_from': r[1], 'ayah_to': r[1]})
        open_run = True
    for g in out:
        g['halves'] = 1 if (g['ayah_to'] - g['ayah_from'] + 1) * 2 <= PAGE_TOTAL[g['page']] else 2
    return out

def covered(segments):
    return {(g['surah'], a) for g in segments if not g.get('deleted_at') for a in range(g['ayah_from'], g['ayah_to'] + 1)}

def hifz_stats(segments):
    have = covered(segments)
    def full(col):
        missing = {r[col] for r in ROWS if (r[0], r[1]) not in have}
        return len({r[col] for r in ROWS} - missing)
    return {'pages': full(2), 'juz': full(3)}

def mistakes(segments, tests, sort):
    live = {g['id']: g for g in segments if not g.get('deleted_at')}
    found = {}
    for t in tests:
        g = live.get(t.get('segment_id'))
        if not g or t.get('deleted_at'):
            continue
        for a in set(t.get('error_ayat') or []):
            m = found.setdefault((g['surah'], a), {'surah': g['surah'], 'ayah': a, 'count': 0, 'last': ''})
            m['count'] += 1
            m['last'] = max(m['last'], t['tested_on'])
    out = sorted(found.values(), key=lambda m: (m['surah'], m['ayah']))
    if sort != 'surah':
        out.sort(key=lambda m: m['count'], reverse=True)   # stable: ties stay in mushaf order
        out.sort(key=lambda m: m['last'], reverse=True) if sort == 'recent' else out.sort(key=lambda m: (m['count'], m['last']), reverse=True)
    return out

def recite_records(segments, page, start, shown, stumbled):
    """start=(surah, ayah); shown = ayat with no hidden word left; stumbled = ayat the person marked."""
    shown, stumbled = {tuple(x) for x in shown}, {tuple(x) for x in stumbled}
    records, used = [], set()
    segs = sorted((g for g in segments if not g.get('deleted_at') and g['page'] == page), key=lambda g: (g['surah'], g['ayah_from'], g['id']))
    for g in segs:
        ayat = [(g['surah'], a) for a in range(g['ayah_from'], g['ayah_to'] + 1)]
        if ayat[0] < tuple(start) or any(a not in shown for a in ayat):
            continue
        bad = [a for a in ayat if a in stumbled]
        used.update(bad)
        records.append({'segment_id': g['id'], 'errors': len(bad), 'error_ayat': [a[1] for a in bad]})
    return {'records': records, 'unrecorded': [list(a) for a in sorted(stumbled - used)]}

def quiz(text, segments, today, count=5):
    ordinal = datetime.date.fromisoformat(today).toordinal()
    have = covered(segments)
    seen = Counter(text.values())
    num = lambda a: a[0] * 1000 + a[1]
    cands = [(s, a) for (s, a) in have if (s, a + 1) in have and seen[text[(s, a)]] == 1]
    cands.sort(key=lambda a: ((ordinal * 131 + num(a) * 7919) % 9973, a))
    out = []
    for p in cands:
        if len(out) == count:
            break
        ans = (p[0], p[1] + 1)
        used = {text[p], text[ans]}
        key = lambda a: ((ordinal * 131 + num(a) * 7919 + num(p) * 31) % 9973, a)
        near = sorted((a for a in have if a[0] == p[0]), key=key)
        far = sorted((a for a in have if a[0] != p[0]), key=key)
        wrong = []
        for a in near + far:
            if len(wrong) < 2 and text[a] not in used:
                wrong.append(a); used.add(text[a])
        if len(wrong) < 2:
            continue
        correct = (ordinal + p[0] + p[1]) % 3
        options = wrong[:]; options.insert(correct, ans)
        out.append({'prompt': list(p), 'options': [list(a) for a in options], 'correct': correct})
    return out

def seg(i, s, a, b, **kw):
    return {'id': i, 'surah': s, 'page': POS[(s, a)][2], 'ayah_from': a, 'ayah_to': b, **kw}

def build():
    text = load_text()
    mulk = [{**g, 'id': f'm{i}'} for i, g in enumerate(selection_parts('surah', [67]))]
    sel = [('one surah', 'surah', [67]), ('two touching surahs', 'surah', [113, 114]), ('two apart, given reversed', 'surah', [78, 1]),
           ('juz 30', 'juz', [30]), ('touching juz', 'juz', [2, 1]), ('nothing', 'surah', [])]
    stats = [('empty', []), ('al-mulk', mulk), ('one deleted', [dict(mulk[0], deleted_at='2026-01-01T00:00:00Z')] + mulk[1:]),
             ('juz 30', [{**g, 'id': str(i)} for i, g in enumerate(selection_parts('juz', [30]))])]
    msegs = [seg('a', 67, 1, 12), seg('b', 68, 1, 16), seg('gone', 112, 1, 4, deleted_at='2026-01-01T00:00:00Z')]
    def t(sid, day, ayat, **kw): return {'segment_id': sid, 'tested_on': day, 'error_ayat': ayat, **kw}
    mtests = [t('a', '2026-12-01', [3, 8]), t('a', '2026-12-20', [3, 3]), t('b', '2026-12-25', [4]), t('b', '2026-12-10', [9]), t('b', '2026-12-11', [9]),
              t('gone', '2026-12-26', [1]), t('a', '2026-12-26', [5], deleted_at='2026-12-26T00:00:00Z'), t(None, '2026-12-26', [6]), t('a', '2026-12-02', None)]
    pg = POS[(67, 1)][2]
    last = max(a for s, a in ORDER if s == 67 and POS[(s, a)][2] == pg)
    rsegs = [seg('top', 67, 1, 5), seg('low', 67, 6, last), seg('del', 67, 1, 5, deleted_at='2026-01-01T00:00:00Z')]
    every = [[67, a] for a in range(1, last + 1)]
    rec = [('all recited, clean', [67, 1], every, []), ('two stumbles', [67, 1], every, [[67, 2], [67, 8]]),
           ('started in the middle', [67, 3], every, [[67, 4], [67, 7]]), ('stopped early', [67, 1], every[:5], [[67, 6]]), ('nothing shown', [67, 1], [], [])]
    quizzes = [('al-mulk', mulk, '2026-12-27'), ('al-mulk next day', mulk, '2026-12-28'),
               ('two ayat only: borrows nothing', [seg('x', 112, 1, 2)], '2026-12-27'),
               ('al-ikhlas', [seg('x', 112, 1, 4)], '2026-12-27'),
               ('ar-rahman repeated verses', [{**g, 'id': str(i)} for i, g in enumerate(selection_parts('surah', [55]))], '2026-12-27'),
               ('nothing', [], '2026-12-27')]
    return {
        'levels': LEVELS,
        'selection': [{'name': n, 'kind': k, 'ids': i, 'expect': selection_parts(k, i)} for n, k, i in sel],
        'stats': [{'name': n, 'segments': s, 'expect': hifz_stats(s)} for n, s in stats],
        'mistakes': {'segments': msegs, 'tests': mtests, 'expect': {k: mistakes(msegs, mtests, k) for k in ('most', 'recent', 'surah')}},
        'recite': {'segments': rsegs, 'page': pg, 'cases': [{'name': n, 'start': s, 'shown': sh, 'stumbled': st, 'expect': recite_records(rsegs, pg, s, sh, st)} for n, s, sh, st in rec]},
        'quiz': [{'name': n, 'segments': s, 'today': d, 'expect': quiz(text, s, d)} for n, s, d in quizzes],
    }

if __name__ == '__main__':
    out = ROOT / 'contracts/test_vectors/hifz.json'
    out.write_text(json.dumps(build(), ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8', newline='\n')
    print('wrote', out.name, out.stat().st_size)
