#!/usr/bin/env python3
"""Phase 3 reference implementation (stdlib only) + generator of contracts/test_vectors/*.json.
Owner: Manager. Executable spec for contracts/phase3_routines.md. Members' engines (web TS / mobile Dart)
must produce the same expected values from the same inputs. Run: python tools/phase3_reference.py
Covers start modes fixed/prayer_relative and end modes fixed/prayer_relative/duration (after_previous: unchanged, see algorithms.md)."""
import json, os
from datetime import date, datetime, timedelta

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VEC = os.path.join(ROOT, "contracts", "test_vectors")
LEARN_WINDOW, LEARN_OUTLIER_MIN, MIN_GAP = 8, 90, 15


def hm(s):
    h, m = s.split(":")
    return int(h) * 60 + int(m)


def fmt(m):
    return "%02d:%02d" % (m // 60, m % 60)


def iso_dow(d):
    return date.fromisoformat(d).isoweekday()


# ---- rule L: learning (shift of the finish time, minutes) ----
def learned_shift(deviations):
    d = [x for x in deviations if abs(x) <= LEARN_OUTLIER_MIN]
    vals = d[-LEARN_WINDOW:] if len(d) >= LEARN_WINDOW else [0] + d  # plan = first observation while room
    n, s = len(vals), sum(vals)
    return (2 * s + n) // (2 * n)  # floor(mean + 0.5), integer-exact


def occ_deviations(routine_id, dow, events, before):
    obs = []
    for e in events:
        if (e.get("routine_id") == routine_id and e.get("is_exception") and e.get("status") == "done"
                and e.get("actual_end_at") and not e.get("deleted_at")
                and e["starts_at"][:10] < before and iso_dow(e["starts_at"][:10]) == dow):
            obs.append((e["starts_at"], hm(e["actual_end_at"][11:16]) - hm(e["ends_at"][11:16])))
    return [d for _, d in sorted(obs)]


# ---- rule R: routine applies to a weekday, with per-day overrides ----
def applies(r, dow):
    if not r.get("active", True):
        return False
    mask = r.get("days_mask")
    ok = bool(mask & (1 << (dow - 1))) if mask else r["day_of_week"] == dow
    return ok and (r.get("day_overrides") or {}).get(str(dow), {}).get("active", True) is not False


def effective(r, dow):
    e = dict(r)
    e.update({k: v for k, v in (r.get("day_overrides") or {}).get(str(dow), {}).items() if k != "active"})
    return e


def prayer_min(prayer, d, name):
    return hm(prayer[d][name])


def resolve_day(d, routines, events, prayer, learn_events=None):
    dow = iso_dow(d)
    exc = {e["routine_id"]: e for e in events if e.get("is_exception") and e.get("routine_id")
           and e["starts_at"][:10] == d and not e.get("deleted_at")}
    skipped = set(exc)
    blocks = []
    anchored = [r for r in routines if r.get("anchor_routine_id")]
    for r in sorted([r for r in routines if not r.get("anchor_routine_id")], key=lambda r: r.get("sort_order", 0)):
        if not applies(r, dow) or r["id"] in skipped:
            continue
        x = effective(r, dow)
        st = hm(x["start_time"]) if x["start_mode"] == "fixed" else prayer_min(prayer, d, x["start_prayer"]) + x.get("start_offset_min", 0)
        if x["end_mode"] == "fixed":
            en = hm(x["end_time"])
        elif x["end_mode"] == "prayer_relative":
            en = prayer_min(prayer, d, x["end_prayer"]) + x.get("end_offset_min", 0)
        else:
            en = st + x["duration_min"]
        if x.get("learn", True):
            sh = learned_shift(occ_deviations(r["id"], dow, learn_events if learn_events is not None else events, d))
            if sh and en + sh >= st + 5:
                en += sh
        blocks.append({"id": r["id"], "title": x["title"], "kind": x["kind"], "start": st, "end": en,
                       "margin_min": r.get("margin_min")})
    by_id = {b["id"]: b for b in blocks}
    for r in sorted(anchored, key=lambda r: r.get("sort_order", 0)):   # rule T: a trip leg glued to its anchor routine
        a = by_id.get(r["anchor_routine_id"])
        if a is None and r["anchor_routine_id"] in exc and exc[r["anchor_routine_id"]].get("status") != "skipped":
            ae = exc[r["anchor_routine_id"]]   # the anchor was replaced by a done/planned exception: glue to its effective times
            base = next((x for x in routines if x["id"] == ae["routine_id"]), None)
            if base is not None and applies(base, dow):
                a = {"start": hm((ae.get("actual_start_at") or ae["starts_at"])[11:16]),
                     "end": hm((ae.get("actual_end_at") or ae["ends_at"])[11:16])}
        ov = (r.get("day_overrides") or {}).get(str(dow), {})
        if a is None or r["id"] in skipped or not r.get("active", True) or ov.get("active", True) is False:
            continue
        dur = ov.get("duration_min", r["duration_min"])
        st, en = (a["start"] - dur, a["start"]) if r["anchor_side"] == "before" else (a["end"], a["end"] + dur)
        blocks.append({"id": r["id"], "title": r["title"], "kind": r["kind"], "start": st, "end": en,
                       "margin_min": r.get("margin_min")})
    for e in events:
        if e["starts_at"][:10] != d or e.get("deleted_at") or e.get("status") == "skipped":
            continue
        st = hm((e.get("actual_start_at") or e["starts_at"])[11:16])
        en = hm((e.get("actual_end_at") or e["ends_at"])[11:16])
        blocks.append({"id": e["id"], "title": e["title"], "kind": e["kind"], "start": st, "end": en, "margin_min": None})
    return blocks


# ---- rules M + A: margins around commute blocks, ledger with a balancing account ----
def ledger(blocks, win_start, win_end, trip_margin, safety_pct):
    owner = [None] * (win_end - win_start)
    for b in sorted(blocks, key=lambda b: (b["start"], 0)):
        for m in range(max(b["start"], win_start), min(b["end"], win_end)):
            if owner[m - win_start] is None:
                owner[m - win_start] = b["kind"]
    for b in blocks:
        if b["kind"] != "commute":
            continue
        mg = b["margin_min"] if b["margin_min"] is not None else trip_margin
        for lo, hi in ((b["start"] - mg, b["start"]), (b["end"], b["end"] + mg)):
            for m in range(max(lo, win_start), min(hi, win_end)):
                if owner[m - win_start] is None:
                    owner[m - win_start] = "margin"
    kinds, gaps, crumbs, i = {}, [], 0, 0
    while i < len(owner):
        if owner[i] is None:
            j = i
            while j < len(owner) and owner[j] is None:
                j += 1
            n = j - i
            if n >= MIN_GAP:
                gaps.append({"start": fmt(win_start + i), "end": fmt(win_start + j), "minutes": n,
                             "usable_min": n * (100 - safety_pct) // 100})
            else:
                crumbs += n
            i = j
        else:
            kinds[owner[i]] = kinds.get(owner[i], 0) + 1
            i += 1
    free = sum(g["minutes"] for g in gaps)
    acct = {k: kinds[k] for k in sorted(kinds)}
    return {"accounts": acct, "free_min": free, "crumbs_min": crumbs, "window_min": win_end - win_start,
            "balanced": sum(acct.values()) + free + crumbs == win_end - win_start}, gaps


# ---- rule S: sleep targets, fixed or prayer-anchored ----
def bedtime_target(night, s, prayer):
    """returns minutes since 00:00 of `night` (may exceed 1440)"""
    if s.get("bedtime_prayer"):
        return prayer_min(prayer, night, s["bedtime_prayer"]) + s["bedtime_offset_min"]
    t = hm(s["target_bedtime"])
    return t if t >= 12 * 60 else t + 1440


def wake_target(end_day, s, prayer):
    if s.get("wake_prayer"):
        return prayer_min(prayer, end_day, s["wake_prayer"]) + s["wake_offset_min"]
    return hm(s["target_wake_time"])


def night_check(log, s, prayer):
    night = log["night_date"]
    nxt = (date.fromisoformat(night) + timedelta(days=1)).isoformat()
    bd = hm(log["sleep_start"][11:16]) + (1440 if log["sleep_start"][:10] != night else 0) - bedtime_target(night, s, prayer)
    wd = hm(log["sleep_end"][11:16]) - wake_target(log["sleep_end"][:10], s, prayer)
    return {"night_date": night, "bedtime_dev_min": bd, "bedtime_met": abs(bd) <= s["bedtime_tolerance_min"],
            "wake_dev_min": wd, "wake_met": abs(wd) <= s["wake_tolerance_min"]}


def day_window(d, s, prayer):
    """Rule W. start = wake_prayer+offset, else target_wake_time, else fajr. end = bedtime_prayer+offset, else target_bedtime
    (hour >= 12 same day, else next day), else isha + bedtime_after_isha_min. Minutes since 00:00 of `d` (may exceed 1440)."""
    if s.get("wake_prayer"):
        st = prayer_min(prayer, d, s["wake_prayer"]) + s.get("wake_offset_min", 0)
    elif s.get("target_wake_time"):
        st = hm(s["target_wake_time"])
    else:
        st = prayer_min(prayer, d, "fajr")
    if s.get("bedtime_prayer"):
        en = prayer_min(prayer, d, s["bedtime_prayer"]) + s.get("bedtime_offset_min", 0)
    elif s.get("target_bedtime"):
        t = hm(s["target_bedtime"]); en = t if t >= 12 * 60 else t + 1440
    else:
        en = prayer_min(prayer, d, "isha") + s.get("bedtime_after_isha_min", 90)
    return st, en


def write_trips():
    uni = R("r-uni", "الدوام الجامعي", "university", 1, "08:35", "13:30", mask=65, ov={"1": {"end_time": "14:45"}})
    to = R("t-to", "رحلة: البيت ← الجامعة", "commute", 2, "00:00", None, mask=None, dur=120, start_mode="after_previous",
           anchor_routine_id="r-uni", anchor_side="before", learn=False)
    back = R("t-back", "رحلة: الجامعة ← البيت", "commute", 3, "00:00", None, mask=None, dur=120, start_mode="after_previous",
             anchor_routine_id="r-uni", anchor_side="after", learn=False, ov={"7": {"duration_min": 150}})
    orphan = R("t-orphan", "رحلة بلا أصل", "commute", 4, "00:00", None, mask=None, dur=30, start_mode="after_previous",
               anchor_routine_id="gone", anchor_side="before", learn=False)
    rts = [uni, to, back, orphan]
    ex = lambda id, rid, d, st, en: {"id": id, "routine_id": rid, "is_exception": True, "status": "skipped", "title": "x",
                                     "kind": "other", "starts_at": d + "T" + st, "ends_at": d + "T" + en}
    ev3 = {"id": "e3", "routine_id": "r-uni", "is_exception": True, "status": "done", "title": "الدوام (أُنجز)", "kind": "university",
           "starts_at": "2026-11-29T08:35", "ends_at": "2026-11-29T13:30", "actual_start_at": "2026-11-29T08:35", "actual_end_at": "2026-11-29T13:10"}
    ev4 = {"id": "e4", "routine_id": "r-uni", "is_exception": True, "status": "planned", "title": "الدوام (معدَّل)", "kind": "university",
           "starts_at": "2026-11-30T09:00", "ends_at": "2026-11-30T12:00"}
    evs = [ex("e1", "t-back", "2026-11-22", "13:30", "16:00"), ex("e2", "r-uni", "2026-11-23", "08:35", "14:45"), ev3, ev4]
    P = {"2026-11-%02d" % d: {"fajr": "05:10"} for d in (15, 16, 17, 22, 23, 29, 30)}
    cs = [{"date": d, "expected_blocks": blocks_out(resolve_day(d, rts, evs, P))} for d in sorted(P)]
    m = {c["date"]: c["expected_blocks"] for c in cs}
    T, U, B = "رحلة: البيت ← الجامعة", "الدوام الجامعي", "رحلة: الجامعة ← البيت"
    assert m["2026-11-15"] == [[T, "06:35", "08:35"], [U, "08:35", "13:30"], [B, "13:30", "16:00"]]   # Sunday: return leg 150 (override)
    assert m["2026-11-16"] == [[T, "06:35", "08:35"], [U, "08:35", "14:45"], [B, "14:45", "16:45"]]   # Monday: follows the longer day
    assert m["2026-11-17"] == []                                                                       # Tuesday: nothing
    assert m["2026-11-22"] == [[T, "06:35", "08:35"], [U, "08:35", "13:30"]]                          # this Sunday's return leg skipped
    assert m["2026-11-23"] == []                                                                       # anchor cancelled: both legs vanish
    assert m["2026-11-29"] == [[T, "06:35", "08:35"], ["الدوام (أُنجز)", "08:35", "13:10"], [B, "13:10", "15:40"]]  # done early: return leg follows the real end (+150 Sunday)
    assert m["2026-11-30"] == [[T, "07:00", "09:00"], ["الدوام (معدَّل)", "09:00", "12:00"], [B, "12:00", "14:00"]]  # moved day: legs follow
    led, gaps = ledger(resolve_day("2026-11-16", rts, evs, P), hm("05:10"), hm("22:30"), 15, 10)
    assert led["accounts"] == {"commute": 240, "margin": 30, "university": 370} and led["free_min"] == 400 and led["crumbs_min"] == 0 and led["balanced"], led
    write("routine_trips.json", {"description": "Rule T. A routine with anchor_routine_id + anchor_side ('before'|'after') is a TRIP LEG glued to its anchor routine: before = ends exactly where the anchor starts (start = anchor.start - duration), after = starts exactly where the anchor ends. It runs on exactly the days the anchor runs (its own days_mask is ignored), follows the anchor's effective times (day overrides, learned shift), honours only active/duration_min in its own day_overrides, and is hidden when the anchor is hidden, skipped or missing (orphan), or when its own skipped exception exists. Legs are not anchors themselves (one level).",
                                 "routines": rts, "events": evs, "prayer_times": P, "cases": cs,
                                 "ledger_case": {"date": "2026-11-16", "window": ["05:10", "22:30"], "trip_margin_min": 15, "safety_margin_pct": 10,
                                                 "note": "Derived trip legs are real blocks: reports and /stats must count them exactly like the day screen.",
                                                 "expected_ledger": led, "expected_gaps": gaps}})

def task_order(tasks, today):
    """Rule K (quick tasks): open = kind 'task' and status in (inbox, active). Urgent = priority >= 3.
    Groups: urgent, then due (remind_date <= today), then the rest; inside each group newest created first."""
    op = [t for t in tasks if t["kind"] == "task" and t["status"] in ("inbox", "active")]
    grp = lambda t: 0 if t["priority"] >= 3 else (1 if t.get("remind_date") and t["remind_date"] <= today else 2)
    return [t["id"] for t in sorted(op, key=lambda t: (grp(t), [-ord(c) for c in t["created_at"]]))]


def write_tasks():
    T = lambda id, st, pr, rd, cr, kind="task": {"id": id, "title": id, "kind": kind, "status": st, "priority": pr, "remind_date": rd, "created_at": cr}
    ts = [T("t1", "active", 3, None, "2026-12-01"), T("t2", "active", 0, "2026-12-05", "2026-12-02"), T("t3", "inbox", 1, "2026-12-06", "2026-12-04"),
          T("t4", "active", 0, None, "2026-12-05"), T("t5", "active", 0, None, "2026-12-03"), T("t6", "done", 3, None, "2026-12-02"),
          T("t7", "archived", 0, None, "2026-12-02"), T("t8", "active", 3, None, "2026-12-05", kind="other"), T("t9", "active", 3, None, "2026-12-05"),
          T("t10", "active", 2, "2026-12-10", "2026-12-06")]
    exp = task_order(ts, "2026-12-06")
    assert exp == ["t9", "t1", "t3", "t2", "t10", "t4", "t5"], exp
    write("tasks.json", {"description": "Rule K. Open task = ideas row with kind 'task' and status inbox or active (done/archived and other kinds are excluded). Urgent = priority >= 3. Order: urgent, then due/overdue (remind_date <= today), then the rest; inside each group the newest created_at first.",
                         "today": "2026-12-06", "tasks": ts, "expected_open_order": exp, "expected_urgent": ["t9", "t1"]})


def write_day_rules():
    D = "2026-11-16"; PW = {D: {"fajr": "05:10", "isha": "18:20"}}
    base = {"bedtime_after_isha_min": 90, "target_bedtime": None, "target_wake_time": None,
            "wake_prayer": None, "wake_offset_min": 0, "bedtime_prayer": None, "bedtime_offset_min": 0}
    cs = [("legacy: nothing set -> fajr .. isha+90", {}), ("fixed wake 05:30 and no wake_prayer -> starts 05:30", {"target_wake_time": "05:30"}),
          ("wake_prayer fajr+10 -> 05:20", {"wake_prayer": "fajr", "wake_offset_min": 10}),
          ("wake_prayer wins over target_wake_time", {"wake_prayer": "fajr", "wake_offset_min": 10, "target_wake_time": "05:30"}),
          ("target_bedtime 22:30 -> same day", {"target_bedtime": "22:30"}),
          ("target_bedtime 01:00 -> next day (1500)", {"target_bedtime": "01:00"}),
          ("bedtime_prayer isha+90 wins over target_bedtime", {"bedtime_prayer": "isha", "bedtime_offset_min": 90, "target_bedtime": "22:30"})]
    out = []
    for n, o in cs:
        st = dict(base, **o); a, b = day_window(D, st, PW)
        out.append({"name": n, "settings": st, "expected_start_min": a, "expected_end_min": b})
    assert [(c["expected_start_min"], c["expected_end_min"]) for c in out] == [(310, 1190), (330, 1190), (320, 1190), (320, 1190), (310, 1350), (310, 1500), (310, 1190)]
    sk = {"id": "e-sk", "routine_id": None, "is_exception": False, "status": "skipped", "title": "حدث مُلغى",
          "kind": "other", "starts_at": D + "T10:00", "ends_at": D + "T11:00"}
    assert resolve_day(D, [], [sk], PW) == []
    write("day_rules.json", {"description": "Rule W (day window) and the skipped rule. Window start = wake_prayer+offset, else target_wake_time, else fajr; end = bedtime_prayer+offset, else target_bedtime (hour>=12 same day, else next day), else isha+bedtime_after_isha_min. Minutes since 00:00 of the date (end may exceed 1440). ANY event with status 'skipped' (exception or not) occupies no time: it is not a block, not in gaps, not in the ledger (the UI may still list it struck-through).",
                             "date": D, "prayer_times": PW, "window_cases": out,
                             "skipped_case": {"routines": [], "events": [sk], "expected_blocks": []}})


def write(name, obj):
    with open(os.path.join(VEC, name), "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=2)
        f.write("\n")


def R(id, title, kind, sort, st, en, mask=None, dur=None, ov=None, dow=None, **kw):
    r = {"id": id, "title": title, "kind": kind, "sort_order": sort, "day_of_week": dow or 1, "days_mask": mask,
         "day_overrides": ov or {}, "start_mode": "fixed", "start_time": st,
         "end_mode": "duration" if dur else "fixed", "end_time": en, "duration_min": dur, "active": True, "learn": True}
    r.update(kw)
    return r


def blocks_out(bl):
    return [[b["title"], fmt(b["start"]), fmt(b["end"])] for b in sorted(bl, key=lambda b: (b["start"], b["end"]))]


def main():
    # 1) multi-day routines
    P = {"2026-11-%02d" % d: {"fajr": "05:10", "dhuhr": "11:40"} for d in (15, 16, 17, 18, 20, 21, 23)}
    routines = [
        R("r-uni", "الدوام الجامعي", "university", 1, "08:35", "13:30", mask=65, ov={"1": {"end_time": "14:45"}}),
        R("r-inst", "معهد المحاسبة البريطاني", "course", 2, "17:00", "19:00", mask=5, ov={"3": {"start_time": "17:30"}}),
        R("r-acc", "كورس المحاسبة", "course", 3, "17:00", "19:00", dow=6, mask=None),
        R("r-read", "قراءة الصباح", "other", 4, "06:00", "06:30", mask=127, ov={"5": {"active": False}}),
    ]
    events = [{"id": "e-skip", "routine_id": "r-inst", "is_exception": True, "status": "skipped", "title": "معهد",
               "kind": "course", "starts_at": "2026-11-16T17:00", "ends_at": "2026-11-16T19:00"}]
    cases = []
    for d in sorted(P):
        cases.append({"date": d, "iso_dow": iso_dow(d), "expected_blocks": blocks_out(resolve_day(d, routines, events, P))})
    byd = {c["date"]: c["expected_blocks"] for c in cases}
    assert byd["2026-11-15"] == [["قراءة الصباح", "06:00", "06:30"], ["الدوام الجامعي", "08:35", "13:30"]]   # Sunday
    assert ["الدوام الجامعي", "08:35", "14:45"] in byd["2026-11-16"]                                        # Monday override
    assert not any(b[0].startswith("معهد") for b in byd["2026-11-16"])                                       # skipped by exception
    assert ["معهد المحاسبة البريطاني", "17:00", "19:00"] in byd["2026-11-23"]                               # Monday, no exception
    assert ["معهد المحاسبة البريطاني", "17:30", "19:00"] in byd["2026-11-18"]                               # Wednesday override
    assert byd["2026-11-17"] == [["قراءة الصباح", "06:00", "06:30"]]                                         # Tuesday
    assert byd["2026-11-20"] == []                                                                          # Friday: reading off
    assert byd["2026-11-21"][-1] == ["كورس المحاسبة", "17:00", "19:00"]                                      # legacy day_of_week row
    write("routine_multiday.json", {"description": "ONE routine over many days (days_mask, ISO bit=isoDow-1) with per-weekday overrides, legacy day_of_week fallback, active:false override, and an exception event. Blocks listed as [title,start,end] sorted by start.",
                                    "routines": routines, "events": events, "prayer_times": P, "cases": cases})

    # 2) the full Monday + ledger
    D = "2026-11-16"
    rt = [
        R("m1", "المشي إلى محطة العاصمة", "commute", 1, "07:50", None, mask=1, dur=30),
        R("m2", "الباص إلى الجامعة", "commute", 2, "08:30", None, mask=1, dur=120),
        R("m3", "محاضرة 1", "university", 3, "10:30", "12:20", mask=1),
        R("m4", "محاضرة 2", "university", 4, "12:30", "13:30", mask=1),
        R("m5", "صلاة الظهر", "prayer", 5, "13:30", None, mask=1, dur=15),
        R("m6", "الباص إلى المعهد", "commute", 6, "14:45", None, mask=1, dur=105),
        R("m7", "المعهد", "course", 7, "17:00", "19:00", mask=1),
        R("m8", "صلاة العشاء", "prayer", 8, "19:00", None, mask=1, dur=30),
        R("m9", "العودة إلى البيت", "commute", 9, "19:30", None, mask=1, dur=40),
    ]
    PM = {D: {"fajr": "05:10"}}
    bl = resolve_day(D, rt, [], PM)
    led, gaps = ledger(bl, hm("05:10"), hm("22:30"), 15, 10)
    assert led["accounts"] == {"commute": 295, "course": 120, "margin": 70, "prayer": 45, "university": 170}, led
    assert led["free_min"] == 330 and led["crumbs_min"] == 10 and led["balanced"] and led["window_min"] == 1040
    assert [(g["start"], g["end"]) for g in gaps] == [("05:10", "07:35"), ("13:45", "14:30"), ("16:45", "17:00"), ("20:25", "22:30")]
    write("monday_full_day.json", {"description": "Full Monday from the owner's real week. Window = wake (fajr+0) .. target_bedtime. Rules: earliest block wins overlaps; commute blocks get margin before/after (trip_margin_min=15) clipped by other blocks; free = gaps >= 15 min; usable = minutes*(100-safety_margin_pct)/100 floored; crumbs = gaps < 15. Invariant: sum(accounts)+free+crumbs = window.",
                                  "settings": {"trip_margin_min": 15, "safety_margin_pct": 10, "target_bedtime": "22:30", "wake_prayer": "fajr", "wake_offset_min": 0},
                                  "date": D, "prayer_times": PM, "routines": rt, "window": ["05:10", "22:30"],
                                  "expected_blocks": blocks_out(bl), "expected_gaps": gaps, "expected_ledger": led})

    # 3) learning
    cases = [("no observations", [], 0), ("one early finish (-10): plan 20:10 -> 20:05", [-10], -5),
             ("then on time: 20:10, 20:00, 20:10 -> 20:07", [-10, 0], -3), ("-5 -> mean -2.5 rounds half up", [-5], -2),
             ("+5 -> mean 2.5 rounds half up", [5], 3), ("outlier > 90 min ignored", [-10, 120], -5),
             ("full window of 10 values, no seed", [-10] * 10, -10), ("7 values + seed fills the window of 8", [-8] * 7, -7),
             ("window keeps the 8 most recent", [-60, -60, 0, 0, 0, 0, 0, 0, 0, 0], 0)]
    for n, dv, ex in cases:
        assert learned_shift(dv) == ex, (n, learned_shift(dv))
    home = R("h1", "العودة إلى البيت", "commute", 1, "19:30", "20:10", mask=1)
    mk = lambda d, act: {"id": "o" + d, "routine_id": "h1", "is_exception": True, "status": "done", "title": "العودة إلى البيت",
                         "kind": "commute", "starts_at": d + "T19:30", "ends_at": d + "T20:10", "actual_end_at": d + "T" + act}
    ev1, ev2 = mk("2026-11-02", "20:00"), mk("2026-11-09", "20:10")
    PL = {d: {"fajr": "05:10"} for d in ("2026-11-16", "2026-11-17")}
    ends = lambda evs, d: fmt(resolve_day(d, [home], evs, PL, learn_events=evs)[0]["end"]) if resolve_day(d, [home], evs, PL, learn_events=evs) else None
    assert ends([], "2026-11-16") == "20:10" and ends([ev1], "2026-11-16") == "20:05" and ends([ev1, ev2], "2026-11-16") == "20:07"
    write("routine_learning.json", {
        "description": "Rule L. shift = floor((2*S+n)/(2*n)) over the last 8 values; values = [0 (the plan, only while there is room)] + deviations (actual_end - planned ends_at, minutes, oldest first); |deviation| > 90 is ignored. Learning key = (routine, ISO weekday). Round half UP (not banker's, not away-from-zero).",
        "shift_cases": [{"name": n, "deviations": dv, "expected_shift_min": ex} for n, dv, ex in cases],
        "from_events": {"routine": home, "prayer_times": PL,
                        "cases": [{"name": "no occurrences", "events": [], "date": "2026-11-16", "expected_end": "20:10"},
                                  {"name": "one early arrival (20:00 vs plan 20:10)", "events": [ev1], "date": "2026-11-16", "expected_end": "20:05"},
                                  {"name": "then arrival on plan", "events": [ev1, ev2], "date": "2026-11-16", "expected_end": "20:07"},
                                  {"name": "an occurrence dated AFTER the day being resolved is ignored", "events": [mk("2026-11-23", "19:00")], "date": "2026-11-16", "expected_end": "20:10"},
                                  {"name": "other weekday is not affected", "events": [ev1, ev2], "date": "2026-11-17", "expected_end": None}]}})

    # 4) prayer-anchored sleep
    PS = {"2026-11-15": {"fajr": "05:10", "isha": "18:20"}, "2026-11-16": {"fajr": "05:11", "isha": "18:19"},
          "2026-11-17": {"fajr": "05:12", "isha": "18:18"}}
    st = {"bedtime_prayer": "isha", "bedtime_offset_min": 90, "wake_prayer": "fajr", "wake_offset_min": 0,
          "target_bedtime": "22:30", "target_wake_time": "05:30", "bedtime_tolerance_min": 30, "wake_tolerance_min": 30}
    logs = [{"night_date": "2026-11-15", "sleep_start": "2026-11-15T19:55", "sleep_end": "2026-11-16T05:20"},
            {"night_date": "2026-11-16", "sleep_start": "2026-11-16T21:30", "sleep_end": "2026-11-17T05:12"}]
    exp = [night_check(l, st, PS) for l in logs]
    assert exp[0] == {"night_date": "2026-11-15", "bedtime_dev_min": 5, "bedtime_met": True, "wake_dev_min": 9, "wake_met": True}
    assert exp[1]["bedtime_dev_min"] == 101 and exp[1]["bedtime_met"] is False and exp[1]["wake_dev_min"] == 0
    fixed = dict(st, bedtime_prayer=None, wake_prayer=None)
    write("sleep_anchor.json", {"description": "Rule S. A prayer-anchored target (isha+90, fajr+0) moves with each night's prayer times; if *_prayer is null the fixed target_bedtime/target_wake_time rule is unchanged. Bedtime target belongs to night_date; wake target to the date of sleep_end. dev = actual - target in minutes (positive = later).",
                                "prayer_times": PS, "settings_anchored": st, "settings_fixed": fixed, "logs": logs,
                                "expected_anchored": exp, "expected_fixed": [night_check(l, fixed, PS) for l in logs]})
    write_day_rules()
    write_trips()
    write_tasks()
    print("ok: reference asserts passed; vectors written")



if __name__ == "__main__":
    main()
    import phase4_reference
    phase4_reference.main()
