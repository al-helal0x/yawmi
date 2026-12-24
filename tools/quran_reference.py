#!/usr/bin/env python3
"""Executable spec of contracts/quran_memory.md. Integers only.
  python tools/quran_reference.py          check vectors
  python tools/quran_reference.py --write  regenerate vectors
"""
import json, sys, pathlib
from datetime import date

DEFAULTS = {"sec_per_page": 120, "near_min": 8, "far_min": 12, "ordered_pct": 70,
            "prompts": 3, "errors_minor_max": 2, "errors_struggle_max": 5,
            "rest_dow": [5], "focus": {}, "gap_days": 14, "assess_days": 3,
            "assess_prompts": 8, "weak_below": 800, "pause_factor": 3,
            "new_passes": 3, "week_days": 6}
S_MIN, S_MAX = 10, 1800            # stability in tenths of a day

def half_up(n, d): return (2 * n + d) // (2 * d)
def days(a, b): return (date.fromisoformat(b) - date.fromisoformat(a)).days

def initial_s10(rating10):
    for below, s in ((55, 30), (70, 60), (75, 100), (80, 140), (85, 210), (90, 300)):
        if rating10 < below: return s
    return 450

def retrievability(s10, t):        # permille
    return half_up(9000 * s10, 9 * s10 + 10 * max(t, 0))

def grade_errors(errors, halves, cfg):
    e = errors * 2 // halves       # per full page
    if e == 0: return "fluent"
    if e <= cfg["errors_minor_max"]: return "minor"
    if e <= cfg["errors_struggle_max"]: return "struggled"
    return "forgot"

START = {"direct": "fluent", "cued": "struggled", "none": "forgot"}

def next_s10(s10, grade, r, other=False):
    if grade == "fluent": inc = min(1500, 10 * (1000 - r))
    elif grade == "minor": inc = min(500, 4 * (1000 - r))
    elif grade == "struggled": inc = 0
    else: inc = -600
    if other and inc > 0: inc = half_up(inc * 12, 10)
    return max(S_MIN, min(S_MAX, half_up(s10 * (1000 + inc), 1000)))

def state(seg, tests, today, cfg):
    """Replay the append-only log. Nothing derived is ever stored."""
    s = {"c": initial_s10(seg["rating10"]), "s": initial_s10(seg["rating10"])}
    last = {"c": seg["memorized_on"], "s": seg["memorized_on"]}
    retry = {"c": None, "s": None}
    passed, failing = set(), False
    for x in sorted((x for x in tests if x["segment"] == seg["id"] and x["tested_on"] <= today),
                    key=lambda x: (x["tested_on"], x["at"], x["id"])):
        updates = []
        if x.get("errors") is not None:
            g = grade_errors(x["errors"], seg["halves"], cfg)
            updates.append(("c", g))
            failing = g in ("struggled", "forgot")
            if not failing: passed.add(x["tested_on"])
        if x.get("start") is not None:
            updates.append(("s", START[x["start"]]))
        for k, g in updates:
            r = retrievability(s[k], days(last[k], x["tested_on"]))
            s[k] = next_s10(s[k], g, r, x.get("other", False))
            last[k] = x["tested_on"]
            retry[k] = x["tested_on"] if g in ("struggled", "forgot") else None
    rc = retrievability(s["c"], days(last["c"], today))
    rs = retrievability(s["s"], days(last["s"], today))
    return {"s10_cont": s["c"], "s10_start": s["s"], "r_cont": rc, "r_start": rs, "r": min(rc, rs),
            "pass_days": len(passed), "failing": failing,
            "retry_cont": bool(retry["c"] and retry["c"] < today),
            "retry_start": bool(retry["s"] and retry["s"] < today)}

def assessing(tests, today, cfg):
    seen = sorted({x["tested_on"] for x in tests if x["tested_on"] < today})
    if not seen: return False
    if days(seen[-1], today) >= cfg["gap_days"]: return True
    for i in range(len(seen) - 1, 0, -1):
        if days(seen[i - 1], seen[i]) >= cfg["gap_days"]:
            return len(seen) - i < cfg["assess_days"]
    return False

def plan_day(segments, tests, today, settings=None):
    cfg = {**DEFAULTS, **(settings or {})}
    dow = date.fromisoformat(today).isoweekday()
    segs = sorted(segments, key=lambda g: (g["page"], g["ayah_from"], g["id"]))
    st = {g["id"]: state(g, tests, today, cfg) for g in segs}
    assess = assessing(tests, today, cfg)
    cap = lambda minutes: minutes * 120 // cfg["sec_per_page"]     # half pages
    def is_near(g):
        age = days(g["memorized_on"], today)
        if not g.get("is_new") or age < 0: return False
        if st[g["id"]]["pass_days"] < cfg["new_passes"]: return True   # however long the gap
        return dow in cfg["rest_dow"] and age <= cfg["week_days"]
    near = [g for g in segs if is_near(g)]
    near.sort(key=lambda g: (-date.fromisoformat(g["memorized_on"]).toordinal(), g["page"]))
    picked, used = [], 0
    for g in near:
        if used + g["halves"] > cap(cfg["near_min"]): break
        picked.append(g); used += g["halves"]
    near_ids = {g["id"] for g in picked}
    far = [g for g in segs if g["id"] not in near_ids]
    far_cap = cap(cfg["far_min"])
    budget = half_up(far_cap * cfg["ordered_pct"], 100)
    if assess: budget = budget // 2
    block = []
    if far:
        weakest = lambda g: (not st[g["id"]]["retry_cont"], st[g["id"]]["r"], g["page"], g["ayah_from"])
        focus = cfg["focus"].get(str(dow), [])
        pool = [g for g in far if g["surah"] in focus and st[g["id"]]["r"] < 950]
        if not pool or any(st[g["id"]]["retry_cont"] or st[g["id"]]["r"] < 600 for g in far): pool = far
        seed = min(pool, key=weakest)
        i = far.index(seed); lo = hi = i; used = seed["halves"]
        while True:                                  # forward first, then backward
            if hi + 1 < len(far) and far[hi + 1]["page"] - far[hi]["page"] <= 1 \
                    and used + far[hi + 1]["halves"] <= budget:
                hi += 1; used += far[hi]["halves"]
            elif lo > 0 and far[lo]["page"] - far[lo - 1]["page"] <= 1 \
                    and used + far[lo - 1]["halves"] <= budget:
                lo -= 1; used += far[lo]["halves"]
            else: break
        block = far[lo:hi + 1]
    in_block = {g["id"] for g in block}
    seed_n = date.fromisoformat(today).toordinal()
    rest = sorted((g for g in far if g["id"] not in in_block),
                  key=lambda g: (not st[g["id"]]["retry_start"], (seed_n * 131 + g["page"] * 7919) % 9973, g["id"]))
    prompts = rest[:cfg["assess_prompts"] if assess else cfg["prompts"]]
    weak = sum(g["halves"] for g in segs if st[g["id"]]["r"] < cfg["weak_below"])
    if assess: reason = "assess"
    elif dow in cfg["rest_dow"]: reason = "rest_day"
    elif any(g.get("is_new") and st[g["id"]]["pass_days"] < cfg["new_passes"]
             and st[g["id"]]["failing"] for g in segs): reason = "stabilize_new"
    elif weak > cfg["pause_factor"] * far_cap: reason = "consolidate"
    else: reason = None
    return {"mode": "assess" if assess else "normal",
            "near": [g["id"] for g in picked], "block": [g["id"] for g in block],
            "prompts": [g["id"] for g in prompts],
            "new_allowed": reason is None, "new_paused_reason": reason}

# ---------------- positions and ranges ----------------
def load_rows():
    p = pathlib.Path(__file__).resolve().parent.parent / "contracts" / "quran_positions.json"
    return json.loads(p.read_text(encoding="utf-8"))["rows"]

def position_of(rows, surah, ayah):
    for s, a, page, juz, hizb, rub in rows:
        if (s, a) == (surah, ayah): return {"page": page, "juz": juz, "hizb": hizb, "rub": rub}
    return None

def split_range(rows, sf, af, st, at):
    """One segment per (page, surah). None for an unknown or reversed range."""
    if position_of(rows, sf, af) is None or position_of(rows, st, at) is None or (sf, af) > (st, at):
        return None
    total = {}
    for r in rows: total[r[2]] = total.get(r[2], 0) + 1
    out = []
    for s, a, page, *_ in rows:
        if not (sf, af) <= (s, a) <= (st, at): continue
        if out and out[-1]["page"] == page and out[-1]["surah"] == s: out[-1]["ayah_to"] = a
        else: out.append({"surah": s, "page": page, "ayah_from": a, "ayah_to": a})
    for g in out:
        g["halves"] = 1 if (g["ayah_to"] - g["ayah_from"] + 1) * 2 <= total[g["page"]] else 2
    return out

def range_cases(rows):
    pos = [(1, 1), (2, 1), (2, 142), (2, 253), (4, 1), (67, 1), (114, 6), (2, 287), (115, 1)]
    rng = [(2, 1, 2, 5), (2, 6, 2, 16), (4, 1, 4, 14), (112, 1, 114, 6), (13, 1, 14, 3), (2, 10, 2, 9), (1, 1, 1, 8)]
    return {"positions": [{"surah": s, "ayah": a, "expected": position_of(rows, s, a)} for s, a in pos],
            "ranges": [{"from": [a, b], "to": [c, d], "expected": split_range(rows, a, b, c, d)} for a, b, c, d in rng]}

# ---------------- vectors ----------------
def seg(i, surah, page, rating10, on="2026-12-01", halves=2, new=False, ayah=1):
    return {"id": i, "surah": surah, "page": page, "ayah_from": ayah, "halves": halves,
            "rating10": rating10, "memorized_on": on, "is_new": new}
def test(i, sid, on, errors=None, start=None, other=False):
    return {"id": i, "segment": sid, "tested_on": on, "at": on + "T06:00:00Z",
            "errors": errors, "start": start, "other": other}

def cases():
    a, b = seg("a", 4, 77, 85), seg("b", 5, 106, 50)
    state_cases = [
        ("never tested, 40 days, strong", a, [], "2027-01-10"),
        ("never tested, 40 days, weak", b, [], "2027-01-10"),
        ("same day repeat does not inflate", a, [test("1", "a", "2026-12-01", 0)], "2026-12-01"),
        ("fluent after a gap grows stability", a, [test("1", "a", "2027-01-10", 0)], "2027-01-10"),
        ("fluent heard by another", a, [test("1", "a", "2027-01-10", 0, other=True)], "2027-01-10"),
        ("minor errors", a, [test("1", "a", "2026-12-31", 2)], "2027-01-05"),
        ("struggled keeps stability", a, [test("1", "a", "2026-12-31", 4)], "2027-01-05"),
        ("forgot shrinks stability", a, [test("1", "a", "2026-12-31", 9)], "2027-01-05"),
        ("start cued, continuation fluent", a, [test("1", "a", "2026-12-31", 0, "cued")], "2027-01-05"),
        ("half page: 2 errors count as 4", seg("h", 2, 2, 70, halves=1),
         [test("1", "h", "2026-12-11", 2)], "2026-12-11"),
        ("log order does not matter", a,
         [test("2", "a", "2027-01-10", 0), test("1", "a", "2026-12-20", 9)], "2027-01-10"),
    ]
    library = [seg(f"n{p}", 4, p, 70) for p in range(77, 83)] + \
              [seg(f"m{p}", 5, p, 50) for p in range(106, 112)] + \
              [seg(f"j{p}", 78, p, 85) for p in range(582, 586)]
    recent = [test("r", "n77", "2026-12-22", 0)]
    fresh = seg("new", 7, 151, 70, on="2026-12-22", halves=1, new=True)
    fresh4 = seg("new4", 7, 152, 70, on="2026-12-18", halves=1, new=True)
    plan_cases = [
        ("weakest block, contiguous", library, recent, "2026-12-23", None),
        ("weekday focus is honoured", library, recent, "2026-12-16", {"focus": {"3": [78]}}),
        ("struggled segment returns next day", library,
         recent + [test("s", "n80", "2026-12-22", 4)], "2026-12-23", None),
        ("yesterday's new part comes first", library + [fresh], recent, "2026-12-23", None),
        ("four day break: unfinished new part comes back", library + [fresh4],
         recent + [test("p", "new4", "2026-12-18", 0)], "2026-12-23", None),
        ("stumble on the new part pauses new memorization", library + [fresh4],
         recent + [test("p", "new4", "2026-12-23", 4)], "2026-12-23", None),
        ("three passing days release the new part", library + [fresh4],
         recent + [test(f"p{d}", "new4", f"2026-12-{d}", 0) for d in (18, 19, 20)],
         "2026-12-23", None),
        ("rest day has no new part", library, recent, "2026-12-25", None),
        ("return after a long gap", library, [test("r", "n77", "2026-12-02", 0)], "2027-02-01", None),
        ("empty library", [], [], "2026-12-23", None),
    ]
    return state_cases, plan_cases

def build():
    sc, pc = cases()
    return {
        "quran_memory.json": {"cases": [
            {"name": n, "segment": g, "tests": t, "today": d,
             "expected": state(g, t, d, DEFAULTS)} for n, g, t, d in sc]},
        "quran_day_plan.json": {"defaults": DEFAULTS, "cases": [
            {"name": n, "segments": g, "tests": t, "today": d, "settings": s,
             "expected": plan_day(g, t, d, s)} for n, g, t, d, s in pc]},
        "quran_ranges.json": range_cases(load_rows()),
    }

if __name__ == "__main__":
    out = pathlib.Path(__file__).resolve().parent.parent / "contracts" / "test_vectors"
    for name, data in build().items():
        p = out / name
        if "--write" in sys.argv:
            p.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        else:
            assert json.loads(p.read_text(encoding="utf-8")) == data, name
    print("OK")
