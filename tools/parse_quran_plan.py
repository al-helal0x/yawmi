#!/usr/bin/env python3
"""Manager tool: turn the owner's memorization plan (contracts/sources/quran_plan_source.md, the markdown tables of
"بالقرآن نحيا") into structured data: contracts/quran_plan.json. Deterministic; fails on any range it cannot resolve.
usage (project root): python tools/parse_quran_plan.py        (--check: verify only, write nothing)"""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "contracts" / "sources" / "quran_plan_source.md"
OUT = ROOT / "contracts" / "quran_plan.json"

NAMES = ("الفاتحة البقرة آل_عمران النساء المائدة الأنعام الأعراف الأنفال التوبة يونس هود يوسف الرعد إبراهيم الحجر النحل الإسراء الكهف مريم طه الأنبياء "
         "الحج المؤمنون النور الفرقان الشعراء النمل القصص العنكبوت الروم لقمان السجدة الأحزاب سبأ فاطر يس الصافات ص الزمر غافر فصلت الشورى الزخرف الدخان "
         "الجاثية الأحقاف محمد الفتح الحجرات ق الذاريات الطور النجم القمر الرحمن الواقعة الحديد المجادلة الحشر الممتحنة الصف الجمعة المنافقون التغابن الطلاق "
         "التحريم الملك القلم الحاقة المعارج نوح الجن المزمل المدثر القيامة الإنسان المرسلات النبأ النازعات عبس التكوير الانفطار المطففين الانشقاق البروج "
         "الطارق الأعلى الغاشية الفجر البلد الشمس الليل الضحى الشرح التين العلق القدر البينة الزلزلة العاديات القارعة التكاثر العصر الهمزة الفيل قريش الماعون "
         "الكوثر الكافرون النصر المسد الإخلاص الفلق الناس").replace("_", " ").split()
NAMES = [n if n != "آل" else n for n in NAMES]
# "آل عمران" contains a space: re-join it
NAMES = [x for x in " ".join(NAMES).replace("آل عمران", "آل_عمران").split(" ")]
NAMES = [n.replace("_", " ") for n in NAMES]
AYAHS = [7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83,
         182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31,
         50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6]
assert len(NAMES) == 114 and len(AYAHS) == 114 and sum(AYAHS) == 6236, (len(NAMES), len(AYAHS), sum(AYAHS))


def norm(s):
    s = re.sub(r"[ً-ٰٟ]", "", s).replace("ـ", "")
    for a in "أإآٱ":
        s = s.replace(a, "ا")
    return s.replace("ى", "ي").replace("ة", "ه").strip()


INDEX = {norm(n): i + 1 for i, n in enumerate(NAMES)}
assert len(INDEX) == 114, "surah names collide after normalisation"
SURAH_ALT = "|".join(sorted((re.escape(n) for n in NAMES), key=len, reverse=True))
DASH = r"[–\-—]"


def surah(name):
    k = norm(name)
    if k not in INDEX:
        raise ValueError(f"unknown surah name: {name!r}")
    return INDEX[k]


def ref(name, ayah):
    s = surah(name)
    if ayah in ("آخرها", "اخرها"):
        ayah = AYAHS[s - 1]
    a = int(ayah)
    if not 1 <= a <= AYAHS[s - 1]:
        raise ValueError(f"ayah {a} outside surah {s} ({AYAHS[s - 1]} ayat)")
    return [s, a]


def parse_range(text):
    """'البقرة 1–25' | 'البقرة 270–آخرها' | 'البقرة 282 → آل عمران 18' | 'الفاتحة' | 'من عبس إلى التكوير' -> {'from':[s,a],'to':[s,a]}"""
    t = text.strip()
    if not t:
        return None
    m = re.fullmatch(rf"من ({SURAH_ALT}) إلى ({SURAH_ALT})", t)
    if m:
        s1, s2 = surah(m.group(1)), surah(m.group(2))
        return {"from": [s1, 1], "to": [s2, AYAHS[s2 - 1]]}
    m = re.fullmatch(rf"({SURAH_ALT}) (\d+) → ({SURAH_ALT}) (\d+|آخرها)", t)
    if m:
        return {"from": ref(m.group(1), m.group(2)), "to": ref(m.group(3), m.group(4))}
    m = re.fullmatch(rf"({SURAH_ALT}) (\d+){DASH}(\d+|آخرها)", t)
    if m:
        return {"from": ref(m.group(1), m.group(2)), "to": ref(m.group(1), m.group(3))}
    m = re.fullmatch(rf"({SURAH_ALT})(?: كاملة)?", t)
    if m:
        s = surah(m.group(1))
        return {"from": [s, 1], "to": [s, AYAHS[s - 1]]}
    raise ValueError(f"cannot parse range: {text!r}")


def parse_rabt(text):
    t = text.strip()
    if not t:
        return None
    m = re.fullmatch(rf"(\d+){DASH}(\d+)", t)
    if not m:
        raise ValueError(f"cannot parse rabt: {text!r}")
    return [int(m.group(1)), int(m.group(2))]


# Owner-approved corrections of the source plan, keyed by (month, day). The source file itself is never edited.
CORRECTIONS = {
    (10, 1): {"hifz": "المنافقون والتغابن", "hifz_range": {"from": [63, 1], "to": [64, 18]},
              "reason": "the source plan skips surah Al-Munafiqun (63:1-11); the owner approved adding it to day 271 (December 2026)"},
}


def build():
    text = SRC.read_text(encoding="utf-8")
    days, problems, n = [], [], 0
    corrections = []
    sections = re.split(r"### 📅 ", text)[1:]
    for mi, sec in enumerate(sections, start=1):
        for line in sec.splitlines():
            m = re.match(r"\|\s*(\d+)\s*\|(.*)\|\s*☐\s*\|\s*$", line)
            if not m:
                continue
            cells = [c.strip() for c in m.group(2).split("|")]
            if len(cells) != 3:
                problems.append(f"month {mi} day {m.group(1)}: expected 3 cells, got {len(cells)}")
                continue
            hifz, rabt, review = cells
            if not hifz:
                continue  # unused trailing day of the plan
            n += 1
            corr = CORRECTIONS.get((mi, int(m.group(1))))
            was = hifz
            if corr:
                hifz = corr["hifz"]
            try:
                days.append({"n": n, "month": mi, "day": int(m.group(1)), "hifz": hifz, "rabt": rabt, "review": review,
                             "hifz_range": parse_range(was), "rabt_ayat": parse_rabt(rabt), "review_range": parse_range(review)})
                if corr:
                    days[-1]["hifz_range"] = corr["hifz_range"]
                    corrections.append({"n": n, "was": was, "now": hifz, "reason": corr["reason"]})
            except ValueError as e:
                problems.append(f"month {mi} day {m.group(1)}: {e}")
    return days, problems, corrections


def anomalies(days):
    """Things worth a human look (NOT errors): new memorisation moving backwards, or a range with from > to."""
    out, prev = [], None
    for d in days:
        for key in ("hifz_range", "review_range"):
            r = d[key]
            if r and tuple(r["from"]) > tuple(r["to"]):
                out.append(f"day {d['n']} ({d['month']}/{d['day']}): {key} runs backwards: {d['hifz'] if key == 'hifz_range' else d['review']}")
        r = d["hifz_range"]
        if r and prev and tuple(r["from"]) < tuple(prev["from"]):
            out.append(f"day {d['n']} ({d['month']}/{d['day']}): new memorisation starts before the previous day's ({d['hifz']} after {prev['text']})")
        if r:
            prev = {"from": r["from"], "text": d["hifz"]}
    return out


def coverage_gaps(days):
    """Ranges of ayat that no day's new memorisation (`hifz`) covers, as [[s,a],[s,a]] pairs."""
    pre = [0]
    for x in AYAHS:
        pre.append(pre[-1] + x)
    cov = set()
    for d in days:
        r = d["hifz_range"]
        cov.update(range(pre[r["from"][0] - 1] + r["from"][1], pre[r["to"][0] - 1] + r["to"][1] + 1))

    def back(i):
        s = next(s for s in range(1, 115) if i <= pre[s])
        return [s, i - pre[s - 1]]
    gaps, start = [], None
    for i in range(1, pre[-1] + 2):
        if i <= pre[-1] and i not in cov:
            start = i if start is None else start
            end = i
        elif start is not None:
            gaps.append([back(start), back(end)])
            start = None
    return gaps


def main():
    days, problems, corrections = build()
    if problems:
        print("PARSE PROBLEMS:\n  " + "\n  ".join(problems))
        sys.exit(1)
    data = {"source": "بالقرآن نحيا — وجهان يومياً خلال عشرة أشهر (الإصدار الثالث)", "pages_per_day": 2, "total_days": len(days), "corrections": corrections, "coverage_gaps": coverage_gaps(days),
            "surah_ayat": AYAHS, "days": days}
    body = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        ok = OUT.exists() and OUT.read_text(encoding="utf-8").replace("\r\n", "\n") == body
        print("OK: quran_plan.json is up to date." if ok else "FAIL: contracts/quran_plan.json differs from the parsed source.")
        sys.exit(0 if ok else 1)
    OUT.write_text(body, encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(days)} days, {sum(1 for d in days if d['review'])} with review, {sum(1 for d in days if d['rabt'])} with rabt")
    for a in anomalies(days):
        print("NOTE:", a)
    for g in coverage_gaps(days):
        print(f"NOTE: no day memorises surah {g[0][0]}:{g[0][1]} to {g[1][0]}:{g[1][1]} (a gap in the source plan; owner to decide)")


if __name__ == "__main__":
    main()
