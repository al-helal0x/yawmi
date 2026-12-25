#!/usr/bin/env python3
"""Manager tool: verify a Tanzil 'sura|aya|text' file and copy it byte for byte into web and mobile."""
import hashlib, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ['web/public/quran/quran-uthmani.txt', 'mobile/assets/quran/quran-uthmani.txt']

def main(src: str) -> None:
    raw = pathlib.Path(src).read_bytes()
    text = raw.decode('utf-8-sig')
    data = (ROOT / 'web/src/shared/quran/data.ts').read_text(encoding='utf-8')
    rows = json.loads(re.search(r'QURAN_ROWS: number\[\]\[\] = (\[\[.*?\]\]);', data, re.S).group(1))
    ayat = [l.split('|', 2) for l in text.splitlines() if l.strip() and not l.startswith('#')]
    if len(ayat) != len(rows):
        sys.exit(f'FAIL: {len(ayat)} ayah lines, expected {len(rows)}')
    for i, (line, row) in enumerate(zip(ayat, rows)):
        if len(line) != 3 or line[:2] != [str(row[0]), str(row[1])] or not line[2].strip():
            sys.exit(f'FAIL: ayah line {i + 1} does not match surah {row[0]} ayah {row[1]}')
    notice = '\n'.join(l for l in text.splitlines() if l.startswith('#'))
    if 'Tanzil' not in notice or 'Uthmani' not in notice:
        sys.exit('FAIL: the Tanzil Uthmani copyright notice is missing')
    for rel in OUT:
        p = ROOT / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(raw)
    digest = hashlib.sha256(raw).hexdigest()
    (ROOT / 'contracts/quran_text.sha256').write_text(digest + '\n', encoding='ascii')
    print(f'OK: {len(ayat)} ayahs, sha256 {digest}')

if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: python tools/import_quran_text.py <tanzil-file.txt>')
    main(sys.argv[1])
