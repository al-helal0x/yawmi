#!/usr/bin/env python3
"""Phase 4 reference (stdlib only): generated prayer blocks, free gaps with prayer, now-and-next, calibration.
Executable spec for contracts/phase4_prayer.md. Run via `python tools/phase3_reference.py` (it chains this module)."""
import json
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from phase3_reference import hm, fmt, iso_dow, resolve_day, blocks_out, R, day_window, write, MIN_GAP

PRAYERS = ["fajr", "dhuhr", "asr", "maghrib", "isha"]
DEFAULT_PRAYER_SETTINGS = {
    "venues": {
        "mosque_home": {"prep_min": 5, "walk_min": 8, "prayer_min": 12, "return_min": 8},
        "mosque_campus": {"prep_min": 4, "walk_min": 6, "prayer_min": 10, "return_min": 6},
        "mosque_travel": {"prep_min": 3, "walk_min": 5, "prayer_min": 10, "return_min": 2},
        "home": {"prep_min": 4, "walk_min": 0, "prayer_min": 10, "return_min": 0},
    },
    "iqama_offset_min": {"fajr": 20, "dhuhr": 20, "asr": 20, "maghrib": 10, "isha": 10},
    "jumuah": {"prep_min": 10, "walk_min": 8, "prayer_min": 30, "return_min": 8, "iqama_offset_min": 15},
    "enabled": {"fajr": True, "dhuhr": True, "asr": True, "maghrib": True, "isha": True},
    "venue_overrides": [],
}
TIMES = {"fajr": "05:10", "sunrise": "06:30", "dhuhr": "11:40", "asr": "14:30", "maghrib": "16:55", "isha": "18:20"}
ST = {"trip_margin_min": 15, "safety_margin_pct": 10, "target_bedtime": "22:30", "wake_prayer": "fajr", "wake_offset_min": 0}
TITLES = {"fajr": "صلاة الفجر", "dhuhr": "صلاة الظهر", "asr": "صلاة العصر", "maghrib": "صلاة المغرب", "isha": "صلاة العشاء"}


def merged_ps(ps=None):
    out = json.loads(json.dumps(DEFAULT_PRAYER_SETTINGS))
    for k, v in (ps or {}).items():
        if k == "venues":
            for vn, vv in v.items():
                out["venues"].setdefault(vn, {}).update(vv)
        elif k in ("iqama_offset_min", "jumuah", "enabled"):
            out[k].update(v)
        else:
            out[k] = v
    return out


def venue_for(dow, prayer, ps):
    v = "mosque_home"
    for o in ps["venue_overrides"]:          # later entries win
        if dow in o["days"] and prayer in o["prayers"]:
            v = o["venue"]
    return v


def legal_end(prayer, times, win_end):
    nxt = {"fajr": "sunrise", "dhuhr": "asr", "asr": "maghrib", "maghrib": "isha"}
    return hm(times[nxt[prayer]]) if prayer in nxt else win_end


def generated_for_day(d, times, ps):
    dow, out = iso_dow(d), []
    for P in PRAYERS:
        if not ps["enabled"].get(P, True):
            continue
        if P == "dhuhr" and dow == 5:
            prm, off = ps["jumuah"], ps["jumuah"]["iqama_offset_min"]
        else:
            prm, off = ps["venues"][venue_for(dow, P, ps)], ps["iqama_offset_min"][P]
        jama = hm(times[P]) + off
        out.append({"prayer": P, "jama": jama, "start": max(hm(times[P]), jama - (prm["prep_min"] + prm["walk_min"])),
                    "end": jama + prm["prayer_min"] + prm["return_min"]})
    return out


def plan_day(d, routines, events, times, st, ps=None):
    ps = merged_ps(ps)
    explicit = resolve_day(d, routines, events, {d: times})
    ws, we = day_window(d, st, {d: times})
    owner = [None] * (we - ws)   # (kind, segment, title, source, prayer)
    for i, b in enumerate(sorted(explicit, key=lambda b: b["start"])):
        for m in range(max(b["start"], ws), min(b["end"], we)):
            if owner[m - ws] is None:
                owner[m - ws] = (b["kind"], "x%d" % i, b["title"], "explicit", None)
    exp_prayers = [b for b in explicit if b["kind"] == "prayer"]
    gen_out, suppressed = [], []
    for g in generated_for_day(d, times, ps):
        P = g["prayer"]
        if any(hm(times[P]) <= b["start"] < legal_end(P, times, we) for b in exp_prayers):
            suppressed.append(P)
            continue
        cut = False
        for m in range(max(g["start"], ws), min(g["end"], we)):
            o = owner[m - ws]
            if o is None:
                owner[m - ws] = ("prayer", "gen", TITLES[P], "generated", P)
            elif o[3] == "explicit":
                cut = True
        gen_out.append((g, cut))
    for b in explicit:
        if b["kind"] != "commute":
            continue
        mg = b["margin_min"] if b["margin_min"] is not None else st["trip_margin_min"]
        for lo, hi in ((b["start"] - mg, b["start"]), (b["end"], b["end"] + mg)):
            for m in range(max(lo, ws), min(hi, we)):
                if owner[m - ws] is None:
                    owner[m - ws] = ("margin", "margin", "هامش", "margin", None)
    generated = []
    for g, cut in gen_out:
        vis, i = [], 0
        while i < len(owner):
            if owner[i] and owner[i][4] == g["prayer"]:
                j = i
                while j < len(owner) and owner[j] and owner[j][4] == g["prayer"]:
                    j += 1
                vis.append([fmt(ws + i), fmt(ws + j)])
                i = j
            else:
                i += 1
        generated.append({"prayer": g["prayer"], "jama": fmt(g["jama"]), "start": fmt(g["start"]), "end": fmt(g["end"]),
                          "overlap": cut, "visible": vis})
    kinds, gaps, crumbs, i = {}, [], 0, 0
    pct = st["safety_margin_pct"]
    while i < len(owner):
        if owner[i] is None:
            j = i
            while j < len(owner) and owner[j] is None:
                j += 1
            n = j - i
            if n >= MIN_GAP:
                gaps.append({"start": fmt(ws + i), "end": fmt(ws + j), "minutes": n, "usable_min": n * (100 - pct) // 100})
            else:
                crumbs += n
            i = j
        else:
            kinds[owner[i][0]] = kinds.get(owner[i][0], 0) + 1
            i += 1
    free = sum(g["minutes"] for g in gaps)
    led = {"accounts": {k: kinds[k] for k in sorted(kinds)}, "free_min": free, "crumbs_min": crumbs, "window_min": we - ws,
           "balanced": sum(kinds.values()) + free + crumbs == we - ws}
    return {"window": [fmt(ws), fmt(we)], "explicit": blocks_out(explicit), "generated": generated, "suppressed": suppressed,
            "ledger": led, "gaps": gaps, "_owner": owner, "_ws": ws, "_we": we, "_pct": pct}


# ---- now and next (rule N)
CUR = {"university": "event", "course": "event", "work": "event", "other": "event", "prayer": "prayer",
       "commute": "commute", "margin": "margin", "sleep": "sleep"}


def parse_now(s):
    p = [int(x) for x in s.split(":")]
    return p[0] * 3600 + p[1] * 60 + (p[2] if len(p) > 2 else 0)


def segments(plan):
    owner, ws, out, i = plan["_owner"], plan["_ws"], [], 0
    while i < len(owner):
        if owner[i] is None:
            i += 1
            continue
        j = i
        while j < len(owner) and owner[j] and owner[j][:2] == owner[i][:2]:
            j += 1
        out.append({"kind": owner[i][0], "title": owner[i][2], "start": ws + i, "end": ws + j})
        i = j
    return out


def gap_runs(plan):
    owner, ws, out, i = plan["_owner"], plan["_ws"], [], 0
    while i < len(owner):
        if owner[i] is None:
            j = i
            while j < len(owner) and owner[j] is None:
                j += 1
            out.append((ws + i, ws + j))
            i = j
        else:
            i += 1
    return out


def now_and_next(plan, now_s):
    ws, we, pct = plan["_ws"], plan["_we"], plan["_pct"]
    sec = parse_now(now_s)
    segs, gaps = segments(plan), gap_runs(plan)
    if sec < ws * 60:
        cur = {"type": "before_window"}
    elif sec >= we * 60:
        cur = {"type": "after_window"}
    else:
        seg = next((s for s in segs if s["start"] * 60 <= sec < s["end"] * 60), None)
        cur = {"type": CUR[seg["kind"]], "title": seg["title"], "start": fmt(seg["start"]), "end": fmt(seg["end"])} if seg else {"type": "gap"}
    nxt = None
    cand = [s for s in segs if s["kind"] != "margin" and s["start"] * 60 > sec]
    if cand:
        s = min(cand, key=lambda s: s["start"])
        nxt = {"title": s["title"], "start": fmt(s["start"]), "minutes_left": (s["start"] * 60 - sec + 59) // 60}
    sug = None
    if cur["type"] != "commute":
        if cur["type"] == "gap":
            g = next((g for g in gaps if g[0] * 60 <= sec < g[1] * 60), None)
            rem = (g[1] * 60 - sec) // 60 if g else 0
            if g and rem >= MIN_GAP:
                sug = {"from": fmt(sec // 60), "to": fmt(g[1]), "minutes": rem, "usable_min": rem * (100 - pct) // 100}
        if sug is None:
            g = next((g for g in gaps if g[0] * 60 > sec and g[1] - g[0] >= MIN_GAP), None)
            if g:
                n = g[1] - g[0]
                sug = {"from": fmt(g[0]), "to": fmt(g[1]), "minutes": n, "usable_min": n * (100 - pct) // 100}
    return {"current": cur, "next": nxt, "suggestion": sug}


# ---- calibration (rule C)
LIMITS = {"walk": 60, "return": 60, "prayer": 90, "iqama": 60}
FIELD = {"walk": "walk_min", "return": "return_min", "prayer": "prayer_min"}


def median_half_up(v):
    v = sorted(v)
    n = len(v)
    return v[n // 2] if n % 2 else (v[n // 2 - 1] + v[n // 2] + 1) // 2


def suggest_prayer_settings(observations, ps=None, min_obs=5):
    ps = merged_ps(ps)
    groups = {}
    for o in observations:
        if not (0 <= o["minutes"] <= LIMITS[o["kind"]]):
            continue
        key = ("iqama." + o["prayer"]) if o["kind"] == "iqama" else "%s.%s" % (o["venue"], FIELD[o["kind"]])
        groups.setdefault(key, []).append(o["minutes"])
    sug, same, few = [], [], []
    for key in sorted(groups):
        v = groups[key]
        a, b = key.split(".")
        cur = ps["iqama_offset_min"][b] if a == "iqama" else ps["venues"][a][b]
        if len(v) < min_obs:
            few.append({"group": key, "n": len(v)})
        elif median_half_up(v) == cur:
            same.append({"group": key, "n": len(v), "median": median_half_up(v)})
        else:
            sug.append({"group": key, "n": len(v), "median": median_half_up(v), "current": cur})
    return {"suggestions": sug, "unchanged": same, "insufficient": few}


def strip(p):
    return {k: v for k, v in p.items() if not k.startswith("_")}


POMO_FOCUS_S, POMO_BREAK_S = 1500, 300


def pomodoro_focus_seconds(e):
    """Focus seconds inside `e` elapsed seconds of a pomodoro session (25 min focus, 5 min break, repeated)."""
    cyc = POMO_FOCUS_S + POMO_BREAK_S
    return (e // cyc) * POMO_FOCUS_S + min(e % cyc, POMO_FOCUS_S)


def pomodoro_phase(e):
    cyc = POMO_FOCUS_S + POMO_BREAK_S
    k, rem = e // cyc, e % cyc
    if rem < POMO_FOCUS_S:
        return {"phase": "focus", "cycle": k + 1, "remaining_s": POMO_FOCUS_S - rem}
    return {"phase": "break", "cycle": k + 1, "remaining_s": cyc - rem}


def session_minutes(mode, elapsed_s):
    """Minutes to record for a stopped timer session: integer, half up; pomodoro counts focus time only; 0 = record nothing."""
    focus = pomodoro_focus_seconds(elapsed_s) if mode == "pomodoro" else elapsed_s
    return (2 * focus + 60) // 120


def plan_state(planned_min, elapsed_s):
    return {"reached": elapsed_s >= planned_min * 60, "remaining_s": max(0, planned_min * 60 - elapsed_s)}


def habit_count(items, now_minute):
    """How many DONE, non-deleted activities of ONE goal started within +-90 minutes of `now_minute` (minutes since local midnight)
    during the last 28 days (days_ago 0..28)."""
    return sum(1 for it in items if it["status"] == "done" and not it["deleted"] and 0 <= it["days_ago"] <= 28
               and abs(it["start_minute"] - now_minute) <= 90)


# ---- round E: field mode (the app asks what really happened) + goals in pages. See contracts/phase4_field.md.
ASKED_BLOCK_KINDS = ("university", "course", "work", "other")
BLOCK_ASK_WINDOW_MIN = 360     # a block question stays on the card this long after the block ends; later it is only in "missed"
PRAYER_ASK_AFTER_END_MIN = 120  # the prayer questions stay this long after the generated prayer block ends
WAKE_ASK_WINDOW_MIN = 240
MISSED_LIMIT = 5
PRIORITY = {"prayer_done": 0, "prayer_depart": 1, "wake": 2, "block": 3}


def pending_questions(field_mode, skipped, now_min, items):
    """Which question the Now-and-next card shows. All times are minutes since local midnight of TODAY (yesterday is negative).
    items: block {kind, ref, block_kind, end_min, state open|answered}; prayer {kind, ref, start_min, end_min, state none|departed|answered};
    wake {kind, ref, wake_min, state open|answered}. `skipped` = refs the person chose to skip (no effect, never asked again).
    Returns {"now": [...ordered, the first one is shown...], "missed": [up to 5 newest unanswered block questions that expired]}."""
    if not field_mode:
        return {"now": [], "missed": []}
    asked, missed = [], []
    for it in items:
        if it["ref"] in skipped:
            continue
        k = it["kind"]
        if k == "block" and it["state"] == "open" and it["block_kind"] in ASKED_BLOCK_KINDS:
            if it["end_min"] <= now_min < it["end_min"] + BLOCK_ASK_WINDOW_MIN:
                asked.append(("block", it["ref"], it["end_min"]))
            elif now_min >= it["end_min"] + BLOCK_ASK_WINDOW_MIN:
                missed.append((it["end_min"], it["ref"]))
        elif k == "prayer" and it["state"] in ("none", "departed"):
            if it["start_min"] <= now_min < it["end_min"] + PRAYER_ASK_AFTER_END_MIN:
                asked.append(("prayer_depart" if it["state"] == "none" else "prayer_done", it["ref"], it["start_min"]))
        elif k == "wake" and it["state"] == "open":
            if it["wake_min"] <= now_min < it["wake_min"] + WAKE_ASK_WINDOW_MIN:
                asked.append(("wake", it["ref"], it["wake_min"]))
    asked.sort(key=lambda a: (PRIORITY[a[0]], -a[2], a[1]))
    missed.sort(key=lambda m: (-m[0], m[1]))
    return {"now": [{"type": t, "ref": r} for t, r, _ in asked], "missed": [{"type": "block", "ref": r} for _, r in missed[:MISSED_LIMIT]]}


def block_answer(answer, planned_start, planned_end, now, end_choice="planned_end", at_end=None, at_start=None):
    """What an answer to "what did you do?" writes. answer: planned | other | outside (other = an existing routine/task/goal,
    outside = nothing in the app). end_choice: now | planned_end | at (then at_end). start = at_start or the planned start.
    planned -> the occurrence event becomes done with actual times (the existing rule); other/outside -> the planned block is
    skipped (its time becomes free again) and ONE activity covers the real interval (no activity if it is empty)."""
    start = planned_start if at_start is None else at_start
    end = {"now": now, "planned_end": planned_end, "at": at_end}[end_choice]
    if answer == "planned":
        return {"event": {"status": "done", "actual_start": start, "actual_end": end}, "activity": None}
    dur = end - start
    return {"event": {"status": "skipped", "actual_start": None, "actual_end": None},
            "activity": {"start": start, "duration_min": dur} if dur > 0 else None}


def split_prayer(depart, done, walk, prayer, ret):
    """Total time away (depart..done) split by the CURRENT walk/prayer/return minutes as weights, integers, half up; the last part is the
    remainder (never negative). Missing or non-positive total -> None (nothing is measured)."""
    t = done - depart
    s = walk + prayer + ret
    if t <= 0 or s <= 0:
        return None
    w = (2 * t * walk + s) // (2 * s)
    p = (2 * t * prayer + s) // (2 * s)
    r = t - w - p
    if r < 0:
        p, r = p + r, 0
        if p < 0:
            w, p = w + p, 0
    return {"walk_min": w, "prayer_min": p, "return_min": r}


def pace_tenths(acts):
    """Reading pace in tenths of a page per hour from DONE, non-deleted activities of ONE goal in the last 28 days that have both minutes>0 and
    pages>0 (the glue filters). Needs at least 30 minutes in total; else None. tenths = floor((2*600*P + M) / (2*M))."""
    m = sum(a["minutes"] for a in acts)
    pg = sum(a["pages"] for a in acts)
    if m < 30 or pg <= 0:
        return None
    return (2 * 600 * pg + m) // (2 * m)


def pages_for_gap(gap_min, tenths):
    return gap_min * tenths // 600


# ---- round E: task reminders (before the due moment), groups, tasks of the moment. See contracts/phase4_field.md section 8.
DEFAULT_ALLDAY_REMINDER_MIN = 540   # a task with only a date (no time, no prayer) is due at 09:00 local
BEFORE_MIN_LIMIT, BEFORE_MAX_LIMIT, BEFORE_COUNT_LIMIT = 1, 43200, 5
MOMENT_TASKS_LIMIT = 5


def sanitize_before(before):
    """Lead times in minutes: only 1..43200, no duplicates, at most 5 (the largest ones win), stored descending."""
    return sorted({int(b) for b in before if BEFORE_MIN_LIMIT <= int(b) <= BEFORE_MAX_LIMIT}, reverse=True)[:BEFORE_COUNT_LIMIT]


def reminder_instants(kind, date, minute, offset, before, now_date, now_min):
    """Notification instants of one task. kind: 'at' (minute = local minute of remind_at on `date`), 'prayer' (minute = that prayer's local
    minute on `date`, plus `offset`, which may be negative), 'date' (only a date: due at 09:00). The due moment itself is always an instant
    (before_min 0) plus one per lead time. Only instants STRICTLY after now are returned, ascending (ties: the larger lead first).
    The notification id is "<idea id>:r<before_min>"."""
    import datetime as dt
    base = {"at": minute, "prayer": minute + offset, "date": DEFAULT_ALLDAY_REMINDER_MIN}[kind]
    due = dt.datetime.combine(dt.date.fromisoformat(date), dt.time()) + dt.timedelta(minutes=base)
    now = dt.datetime.combine(dt.date.fromisoformat(now_date), dt.time()) + dt.timedelta(minutes=now_min)
    out = [(due - dt.timedelta(minutes=b), b) for b in [0] + sanitize_before(before)]
    out = sorted([(t, b) for t, b in out if t > now], key=lambda x: (x[0], -x[1]))
    return [{"at": t.strftime("%Y-%m-%dT%H:%M"), "before_min": b} for t, b in out]


def normalize_group(name):
    """A group name is trimmed, inner whitespace collapsed to single spaces, cut to 60 characters; empty -> None."""
    if name is None:
        return None
    g = " ".join(name.split())[:60].strip()
    return g or None


def tasks_for_moment(now_min, prayer_end, tasks):
    """Tasks (already filtered by the glue: open, remind_date = today) the Now-and-next card shows under 'tasks of this moment':
    a task tied to a prayer shows from the END of that prayer's block (`prayer_end[prayer]`, a minute of today) until the day ends.
    Order: priority desc, then group (no group last), then id. At most 5; `more` counts the rest."""
    ids = sorted([t for t in tasks if t.get("prayer") in prayer_end and prayer_end[t["prayer"]] <= now_min],
                 key=lambda t: (-t["priority"], t.get("group") is None, t.get("group") or "", t["id"]))
    return {"ids": [t["id"] for t in ids[:MOMENT_TASKS_LIMIT]], "more": max(0, len(ids) - MOMENT_TASKS_LIMIT)}


def main():
    EXP = {"fajr": ("05:17", "05:50"), "dhuhr": ("11:47", "12:20"), "asr": ("14:37", "15:10"),
           "maghrib": ("16:55", "17:25"), "isha": ("18:20", "18:50")}  # iqama 20/20/20/10/10; start = max(adhan, jama - prep - walk)
    mon = [R("m1", "المشي إلى محطة العاصمة", "commute", 1, "07:50", None, mask=1, dur=30),
           R("m2", "الباص إلى الجامعة", "commute", 2, "08:30", None, mask=1, dur=120),
           R("m3", "محاضرة 1", "university", 3, "10:30", "12:20", mask=1), R("m4", "محاضرة 2", "university", 4, "12:30", "13:30", mask=1),
           R("m5", "صلاة الظهر", "prayer", 5, "13:30", None, mask=1, dur=15),
           R("m6", "الباص إلى المعهد", "commute", 6, "14:45", None, mask=1, dur=105), R("m7", "المعهد", "course", 7, "17:00", "19:00", mask=1),
           R("m8", "صلاة العشاء", "prayer", 8, "19:00", None, mask=1, dur=30), R("m9", "العودة إلى البيت", "commute", 9, "19:30", None, mask=1, dur=40)]
    mon_ps = {"venue_overrides": [{"days": [1], "prayers": ["dhuhr", "asr"], "venue": "mosque_campus"},
                                  {"days": [1], "prayers": ["maghrib"], "venue": "mosque_travel"}]}
    scen = [
        ("university_day_explicit_prayers", "2026-11-16", mon, [], mon_ps),
        ("home_day", "2026-11-17", [], [], None),
        ("friday", "2026-11-20", [], [], None),
        ("late_explicit_prayer", "2026-11-17", [R("x1", "صلاة الظهر", "prayer", 1, "13:30", None, mask=2, dur=15)], [], None),
        ("fully_cut_by_fixed_appointment", "2026-11-17", [R("x2", "كورس", "university", 1, "11:30", "12:30", mask=2)], [], None),
    ]
    plans, out = {}, []
    for name, d, rts, evs, ps in scen:
        pl = plan_day(d, rts, evs, TIMES, ST, ps)
        plans[name] = pl
        out.append({"name": name, "date": d, "routines": rts, "events": evs, "prayer_settings": ps or {}, **strip(pl)})
    gens = lambda n: {g["prayer"]: g for g in plans[n]["generated"]}
    home = plans["home_day"]
    assert [(g["start"], g["end"]) for g in home["generated"]] == [EXP[p] for p in PRAYERS] and not any(g["overlap"] for g in home["generated"])
    assert home["ledger"] == {"accounts": {"prayer": 159}, "free_min": 874, "crumbs_min": 7, "window_min": 1040, "balanced": True}, home["ledger"]
    assert (gens("friday")["dhuhr"]["start"], gens("friday")["dhuhr"]["end"]) == ("11:40", "12:33")
    assert plans["late_explicit_prayer"]["suppressed"] == ["dhuhr"] and len(plans["late_explicit_prayer"]["generated"]) == 4
    cut = gens("fully_cut_by_fixed_appointment")["dhuhr"]
    assert cut["visible"] == [] and cut["overlap"] is True
    m = plans["university_day_explicit_prayers"]
    assert m["suppressed"] == ["dhuhr", "isha"] and all(g["overlap"] for g in m["generated"] if g["prayer"] in ("asr", "maghrib"))
    assert gens("university_day_explicit_prayers")["asr"]["visible"] == [["14:40", "14:45"]] and m["ledger"]["balanced"]
    for pl in plans.values():
        assert pl["ledger"]["balanced"]
    write("prayer_blocks.json", {
        "description": "Rule P. Generated prayer blocks (kind 'prayer', source generated, not stored). Per enabled prayer: jama = adhan + iqama_offset_min (Friday dhuhr uses prayer_settings.jumuah); start = max(adhan, jama - (prep+walk)) (nothing is deducted before the adhan); end = jama + prayer + return. Venue per (ISO weekday, prayer) from venue_overrides (later entries win), default mosque_home. SUPPRESSED when any explicit kind=prayer block STARTS inside the prayer's legal time [adhan, next boundary): fajr->sunrise, dhuhr->asr, asr->maghrib, maghrib->isha, isha->window end. Ownership of minutes: explicit blocks first (earliest start wins), then generated (never overwrite explicit; overlap=true if any generated minute was lost to an explicit block), then trip margins. 'visible' = the minutes the prayer really owns.",
        "defaults": DEFAULT_PRAYER_SETTINGS, "prayer_times": TIMES, "settings": ST, "scenarios": out})
    # free gaps before/after
    off = {"enabled": {p: False for p in PRAYERS}}
    fg = []
    for name in ("university_day_explicit_prayers", "home_day"):
        _, d, rts, evs, ps = next(s for s in scen if s[0] == name)
        b = plan_day(d, rts, evs, TIMES, ST, off)
        fg.append({"scenario": name, "without_prayer": {"gaps": b["gaps"], "ledger": b["ledger"]},
                   "with_prayer": {"gaps": plans[name]["gaps"], "ledger": plans[name]["ledger"]}})
    assert fg[1]["without_prayer"]["ledger"]["free_min"] == 1040 and fg[1]["with_prayer"]["ledger"]["free_min"] == 874
    write("free_gaps_with_prayer.json", {"description": "Same day with and without the generated prayer blocks: generated blocks are deducted BEFORE gaps are computed; gaps keep the 15-minute minimum and usable_min = floor(minutes*(100-safety_margin_pct)/100).",
                                         "settings": ST, "cases": fg})
    # now and next
    nroutines = [R("n1", "محاضرة", "university", 1, "09:00", "10:30", mask=2), R("n2", "الباص", "commute", 2, "10:45", None, mask=2, dur=30),
                 R("n3", "نوم", "sleep", 3, "22:00", "22:30", mask=2)]
    npl = plan_day("2026-11-17", nroutines, [], TIMES, ST, None)
    nows = ["04:50", "05:10", "05:20", "07:30:30", "09:00", "10:35", "11:00", "11:45", "13:00", "17:25:01", "22:10", "22:30"]
    cs = [{"now": n, **now_and_next(npl, n)} for n in nows]
    kinds_seen = {c["current"]["type"] for c in cs}
    assert kinds_seen == {"before_window", "gap", "prayer", "event", "margin", "commute", "sleep", "after_window"}, kinds_seen
    byn = {c["now"]: c for c in cs}
    assert byn["07:30:30"]["next"]["minutes_left"] == 90 and byn["07:30:30"]["suggestion"] == {"from": "07:30", "to": "09:00", "minutes": 89, "usable_min": 80}
    assert byn["09:00"]["current"]["type"] == "event" and byn["09:00"]["next"]["title"] == "الباص" and byn["11:00"]["suggestion"] is None
    assert byn["22:10"]["next"] is None and byn["22:30"]["current"] == {"type": "after_window"}
    write("now_and_next.json", {"description": "Rule N. current.type is one of event, prayer, gap, commute, margin, sleep, before_window, after_window; a block that STARTS at 'now' is the current one; window end is exclusive. next = first non-margin segment starting strictly after now; minutes_left = ceil((start - now) / 60 s). suggestion: null while in a commute; else the remaining part of the current gap if it has >= 15 whole minutes left, otherwise the next gap of >= 15 minutes after now; usable_min = floor(minutes*(100-safety_margin_pct)/100). 'now' is HH:MM or HH:MM:SS.",
                                "date": "2026-11-17", "prayer_times": TIMES, "settings": ST, "routines": nroutines,
                                "window": npl["window"], "cases": cs})
    # calibration
    ob = lambda k, v, m: {"kind": k, "venue": v, "minutes": m}
    oi = lambda p, m: {"kind": "iqama", "prayer": p, "minutes": m}
    obs = [ob("walk", "mosque_home", x) for x in (7, 8, 9, 10, 12, 8, 70)] + [ob("return", "mosque_home", x) for x in (8, 9, 10, 8)] \
        + [oi("dhuhr", x) for x in (18, 19, 20, 20, 21, 22)] + [ob("prayer", "mosque_campus", x) for x in (9, 10, 10, 11, 12)] \
        + [oi("fajr", x) for x in (18, 19, 20, 25, 200)]
    res = suggest_prayer_settings(obs)
    assert res["suggestions"] == [{"group": "mosque_home.walk_min", "n": 6, "median": 9, "current": 8}]
    assert [x["group"] for x in res["unchanged"]] == ["iqama.dhuhr", "mosque_campus.prayer_min"]
    assert [x["group"] for x in res["insufficient"]] == ["iqama.fajr", "mosque_home.return_min"]
    write("prayer_calibration.json", {"description": "Rule C. Observations: walk/return/prayer carry a venue, iqama carries a prayer (minutes between adhan and the congregation). Out-of-range values are dropped first (walk/return > 60, prayer > 90, iqama outside 0..60, negative). A group needs >= 5 remaining observations; median rounds half UP with integers ((a+b+1)//2 for an even count). A suggestion appears only if the median differs from the current value. Output groups sorted by key.",
                                      "defaults": DEFAULT_PRAYER_SETTINGS, "observations": obs, "min_observations": 5, "expected": res})

    # timer session (round D)
    sess = [(m, e) for m in ("free", "whole_gap", "minutes") for e in (0, 29, 30, 89, 90, 3600, 5400)]
    sess += [("pomodoro", e) for e in (0, 1499, 1500, 1620, 1800, 2400, 3600, 5400)]
    assert session_minutes("free", 29) == 0 and session_minutes("free", 30) == 1 and session_minutes("free", 90) == 2
    assert session_minutes("pomodoro", 1620) == 25 and session_minutes("pomodoro", 2400) == 35 and session_minutes("pomodoro", 3600) == 50
    phases = [{"elapsed_s": e, **pomodoro_phase(e)} for e in (0, 1499, 1500, 1799, 1800, 3299, 3300)]
    assert phases[2] == {"elapsed_s": 1500, "phase": "break", "cycle": 1, "remaining_s": 300} and phases[4]["phase"] == "focus" and phases[4]["cycle"] == 2
    plans = [{"planned_min": pm, "elapsed_s": e, **plan_state(pm, e)} for pm, e in ((25, 0), (25, 1499), (25, 1500), (25, 1501), (90, 5399), (90, 5400))]
    assert plans[1] == {"planned_min": 25, "elapsed_s": 1499, "reached": False, "remaining_s": 1} and plans[2]["reached"] and plans[3]["remaining_s"] == 0
    write("timer_session.json", {"description": "Round D. Timer sessions (kept on the device, written as ONE activity when stopped). session_minutes: integer minutes recorded = floor((2*S+60)/120) (half up) where S = elapsed seconds, or FOCUS seconds only in pomodoro mode (25 min focus + 5 min break, repeating); 0 means record nothing. pomodoro_phase: phase/cycle/remaining seconds. plan_state: for the whole_gap and minutes modes, reached = elapsed >= planned (a soft cue only, the timer keeps running).",
                                 "session_minutes": [{"mode": m, "elapsed_s": e, "minutes": session_minutes(m, e)} for m, e in sess],
                                 "pomodoro_phase": phases, "plan_state": plans})
    # habit counts (round D)
    it = lambda days_ago, start_minute, status="done", deleted=False: {"days_ago": days_ago, "start_minute": start_minute, "status": status, "deleted": deleted}
    hc = [("empty", 600, []),
          ("window edges are inclusive (+-90)", 600, [it(1, 510), it(1, 690), it(1, 509), it(1, 691)]),
          ("28 days back is included, 29 is not", 600, [it(28, 600), it(29, 600), it(0, 600)]),
          ("not done and deleted do not count", 600, [it(2, 600, "planned"), it(2, 600, "done", True), it(2, 600)]),
          ("evening habit", 1260, [it(d, 1230 + d) for d in range(1, 8)] + [it(3, 600), it(4, 700)]),
          ("future (negative days_ago) never counts", 600, [it(-1, 600), it(1, 600)])]
    cases = [{"name": n, "now_minute": nm, "items": its, "count": habit_count(its, nm)} for n, nm, its in hc]
    assert [c["count"] for c in cases] == [0, 2, 2, 1, 7, 1], [c["count"] for c in cases]
    write("habit_counts.json", {"description": "Round D (gap suggestions from habit). habit_count: done, non-deleted activities of ONE goal whose start is within +-90 minutes of now (minute of local day) during the last 28 days (days_ago 0..28). The platform glue computes days_ago and start_minute from each activity. Used as: score = base * (1 + 0.1 * min(count, 5)) in suggestForGap (see contracts/phase4_timer_habit.md).",
                                "cases": cases})

    # field mode (round E)
    blk = lambda ref, kind, end, state="open": {"kind": "block", "ref": ref, "block_kind": kind, "end_min": end, "state": state}
    pry = lambda ref, a, b, state="none": {"kind": "prayer", "ref": ref, "start_min": a, "end_min": b, "state": state}
    wk = lambda ref, m, state="open": {"kind": "wake", "ref": ref, "wake_min": m, "state": state}
    fq = [
        ("field mode off asks nothing", False, [], 800, [blk("r1:d", "university", 780), pry("p:dhuhr", 700, 740), wk("w", 300)]),
        ("a block question appears when the block ends and stays 6 hours", True, [], 780,
         [blk("a", "university", 780), blk("b", "course", 781)]),
        ("last minute of the window and the minute after (then it is only in missed)", True, [], 1140,
         [blk("a", "university", 780), blk("b", "work", 781)]),
        ("commute, margin, prayer and sleep blocks are never asked; answered ones neither", True, [], 900,
         [blk("c", "commute", 800), blk("m", "free", 800), blk("p", "prayer", 800), blk("s", "sleep", 800), blk("d", "other", 800, "answered")]),
        ("prayer: went? then finished? and nothing before the prayer block starts", True, [], 735,
         [pry("p:dhuhr", 740, 785)]),
        ("prayer: asked from the block start", True, [], 740, [pry("p:dhuhr", 740, 785)]),
        ("prayer: departed -> finished? (asked until 2 hours after the block)", True, [], 904, [pry("p:dhuhr", 740, 785, "departed")]),
        ("prayer: two hours after the block ends it is no longer asked", True, [], 905, [pry("p:dhuhr", 740, 785)]),
        ("prayer answered stops asking", True, [], 750, [pry("p:dhuhr", 740, 785, "answered")]),
        ("priority: finished? > went? > woke? > block; newest first inside a kind", True, [], 800,
         [blk("b1", "university", 700), blk("b2", "course", 760), wk("w", 650), pry("p:dhuhr", 740, 785),
          pry("p:asr", 780, 800, "departed")]),
        ("wake question: from the planned wake minute for 4 hours", True, [], 520, [wk("w", 300)]),
        ("wake question stops after answered", True, [], 320, [wk("w", 300, "answered")]),
        ("skipped refs are never asked and never in missed", True, ["a", "old"], 800,
         [blk("a", "university", 780), blk("old", "course", 100), blk("b", "work", 790)]),
        ("missed keeps the 5 newest; yesterday has negative minutes", True, [], 1300,
         [blk("y", "university", -300)] + [blk("t%d" % i, "course", 100 + i * 10) for i in range(6)]),
    ]
    fcases = [{"name": n, "field_mode": fm, "skipped": sk, "now_min": nm, "items": its, **pending_questions(fm, sk, nm, its)} for n, fm, sk, nm, its in fq]
    fb = {c["name"]: c for c in fcases}
    assert fb["field mode off asks nothing"]["now"] == [] and fb["field mode off asks nothing"]["missed"] == []
    assert fb["a block question appears when the block ends and stays 6 hours"]["now"] == [{"type": "block", "ref": "a"}]
    assert fb["last minute of the window and the minute after (then it is only in missed)"]["now"] == [{"type": "block", "ref": "b"}]
    assert fb["last minute of the window and the minute after (then it is only in missed)"]["missed"] == [{"type": "block", "ref": "a"}]
    assert fb["commute, margin, prayer and sleep blocks are never asked; answered ones neither"]["now"] == []
    assert fb["prayer: went? then finished? and nothing before the prayer block starts"]["now"] == []
    assert fb["prayer: asked from the block start"]["now"] == [{"type": "prayer_depart", "ref": "p:dhuhr"}]
    assert fb["prayer: departed -> finished? (asked until 2 hours after the block)"]["now"] == [{"type": "prayer_done", "ref": "p:dhuhr"}]
    assert fb["prayer: two hours after the block ends it is no longer asked"]["now"] == []
    assert [q["type"] + ":" + q["ref"] for q in fb["priority: finished? > went? > woke? > block; newest first inside a kind"]["now"]] == \
        ["prayer_done:p:asr", "prayer_depart:p:dhuhr", "wake:w", "block:b2", "block:b1"]
    assert fb["wake question: from the planned wake minute for 4 hours"]["now"] == [{"type": "wake", "ref": "w"}]
    assert fb["skipped refs are never asked and never in missed"]["now"] == [{"type": "block", "ref": "b"}] and fb["skipped refs are never asked and never in missed"]["missed"] == []
    mm = fb["missed keeps the 5 newest; yesterday has negative minutes"]["missed"]
    assert len(mm) == 5 and [q["ref"] for q in mm] == ["t5", "t4", "t3", "t2", "t1"]
    write("field_questions.json", {"description": "Round E (field mode). pending_questions: which question the Now-and-next card shows. Minutes since local midnight of today (yesterday negative). Rules in contracts/phase4_field.md section 3. `now` is ordered, the first entry is the one shown; `missed` = up to 5 newest expired block questions.",
                                   "constants": {"block_ask_window_min": BLOCK_ASK_WINDOW_MIN, "prayer_ask_after_end_min": PRAYER_ASK_AFTER_END_MIN, "wake_ask_window_min": WAKE_ASK_WINDOW_MIN, "missed_limit": MISSED_LIMIT},
                                   "cases": fcases})
    ans = [
        ("planned, ended at the planned end", "planned", 540, 630, 700, "planned_end", None, None),
        ("planned, ended now", "planned", 540, 630, 615, "now", None, None),
        ("planned, ended at a given time", "planned", 540, 630, 700, "at", 600, None),
        ("another thing, until now", "other", 540, 630, 600, "now", None, None),
        ("another thing, own start and end", "other", 540, 630, 700, "at", 660, 575),
        ("outside every routine, whole block", "outside", 540, 630, 700, "planned_end", None, None),
        ("another thing with an empty interval -> no activity", "other", 540, 630, 540, "now", None, None),
    ]
    acases = [{"name": n, "answer": a, "planned_start": ps, "planned_end": pe, "now": nw, "end_choice": ec, "at_end": ae, "at_start": ast,
               **block_answer(a, ps, pe, nw, ec, ae, ast)} for n, a, ps, pe, nw, ec, ae, ast in ans]
    assert acases[0]["event"] == {"status": "done", "actual_start": 540, "actual_end": 630} and acases[0]["activity"] is None
    assert acases[3]["activity"] == {"start": 540, "duration_min": 60} and acases[3]["event"]["status"] == "skipped"
    assert acases[4]["activity"] == {"start": 575, "duration_min": 85} and acases[6]["activity"] is None
    sp = [(0, 40, 8, 10, 8), (0, 45, 8, 10, 8), (0, 1, 8, 10, 8), (0, 0, 8, 10, 8), (10, 5, 8, 10, 8), (0, 26, 8, 10, 8), (0, 7, 8, 10, 8), (0, 9, 0, 10, 0), (0, 30, 0, 0, 0)]
    scases = [{"depart": d, "done": e, "walk_min": w, "prayer_min": p, "return_min": r, "split": split_prayer(d, e, w, p, r)} for d, e, w, p, r in sp]
    assert scases[0]["split"] == {"walk_min": 12, "prayer_min": 15, "return_min": 13} and scases[3]["split"] is None and scases[8]["split"] is None
    assert all(c["split"] is None or sum(c["split"].values()) == c["done"] - c["depart"] for c in scases)
    write("field_answers.json", {"description": "Round E. block_answer: what each answer to 'what did you do?' writes (minutes since midnight); split_prayer: the time away (depart..done) split by the current walk/prayer/return minutes as weights, integers half up, return = remainder (never negative), nothing when the total is not positive. See contracts/phase4_field.md sections 4 and 5.",
                                 "block_answer": acases, "split_prayer": scases})
    pc = [("two sessions", [{"minutes": 30, "pages": 10}, {"minutes": 30, "pages": 11}]), ("less than 30 minutes", [{"minutes": 29, "pages": 10}]),
          ("exactly 30 minutes", [{"minutes": 30, "pages": 7}]), ("no pages", [{"minutes": 60, "pages": 0}]), ("empty", []),
          ("fast reader", [{"minutes": 45, "pages": 60}]), ("rounding half up", [{"minutes": 40, "pages": 1}])]
    pcases = [{"name": n, "activities": a, "tenths": pace_tenths(a)} for n, a in pc]
    assert [c["tenths"] for c in pcases] == [210, None, 140, None, None, 800, 15], [c["tenths"] for c in pcases]
    gp = [{"gap_min": g, "tenths": t, "pages": pages_for_gap(g, t)} for g, t in ((60, 210), (45, 210), (15, 210), (90, 800), (30, 15), (120, 0))]
    assert [x["pages"] for x in gp] == [21, 15, 5, 120, 0, 0]
    write("pages_pace.json", {"description": "Round E (goals in pages). pace_tenths: tenths of a page per hour = floor((2*600*P + M)/(2*M)) from M total minutes and P total pages of DONE, non-deleted activities of one goal in the last 28 days that have both values > 0; None when M < 30 or P = 0. pages_for_gap = floor(gap_min * tenths / 600). See contracts/phase4_field.md section 6.",
                              "pace": pcases, "pages_for_gap": gp})

    # task reminders (round E)
    rc = [
        ("prayer, no lead time: only the prayer moment", "prayer", "2026-12-21", 727, 0, [], "2026-12-21", 480),
        ("prayer with offset and a lead time", "prayer", "2026-12-21", 727, 15, [60], "2026-12-21", 480),
        ("negative offset (before the prayer)", "prayer", "2026-12-21", 300, -30, [10], "2026-12-21", 0),
        ("date only: 09:00, a day before and an hour before", "date", "2026-12-28", 0, 0, [1440, 60], "2026-12-20", 600),
        ("instants in the past are dropped", "date", "2026-12-28", 0, 0, [1440, 60], "2026-12-28", 510),
        ("an instant equal to now is dropped", "at", "2026-12-21", 900, 0, [30], "2026-12-21", 870),
        ("exact time with a lead time", "at", "2026-12-21", 900, 0, [10], "2026-12-21", 600),
        ("invalid and extra lead times are sanitized (5 largest valid, no duplicates)", "at", "2026-12-30", 600, 0,
         [0, -5, 50000, 60, 60, 120, 240, 480, 960, 1440], "2026-12-20", 0),
        ("lead time across midnight", "at", "2026-12-21", 30, 0, [60], "2026-12-20", 1200),
        ("everything already passed", "at", "2026-12-20", 600, 0, [60], "2026-12-20", 700),
    ]
    rcases = [{"name": n, "kind": k, "date": d, "minute": m, "offset_min": o, "before_min": b, "now_date": nd, "now_min": nm,
               "instants": reminder_instants(k, d, m, o, b, nd, nm)} for n, k, d, m, o, b, nd, nm in rc]
    ri = {c["name"]: c["instants"] for c in rcases}
    assert [x["at"] for x in ri["prayer, no lead time: only the prayer moment"]] == ["2026-12-21T12:07"]
    assert [(x["at"], x["before_min"]) for x in ri["prayer with offset and a lead time"]] == [("2026-12-21T11:22", 60), ("2026-12-21T12:22", 0)]
    assert [(x["at"], x["before_min"]) for x in ri["negative offset (before the prayer)"]] == [("2026-12-21T04:20", 10), ("2026-12-21T04:30", 0)]
    assert [(x["at"], x["before_min"]) for x in ri["date only: 09:00, a day before and an hour before"]] == \
        [("2026-12-27T09:00", 1440), ("2026-12-28T08:00", 60), ("2026-12-28T09:00", 0)]
    assert [x["at"] for x in ri["instants in the past are dropped"]] == ["2026-12-28T09:00"]
    assert [x["at"] for x in ri["an instant equal to now is dropped"]] == ["2026-12-21T15:00"]
    assert [x["before_min"] for x in ri["invalid and extra lead times are sanitized (5 largest valid, no duplicates)"]] == [1440, 960, 480, 240, 120, 0]
    assert [x["at"] for x in ri["lead time across midnight"]] == ["2026-12-20T23:30", "2026-12-21T00:30"]
    assert ri["everything already passed"] == []
    gcases = [{"name": n, "group": g, "normalized": normalize_group(g)} for n, g in
              (("trimmed and collapsed", "  مشتريات   الظهر "), ("empty", ""), ("only spaces", "   "), ("none", None), ("cut at 60", "ب" * 70))]
    assert [c["normalized"] for c in gcases] == ["مشتريات الظهر", None, None, None, "ب" * 60]
    write("task_reminders.json", {"description": "Round E. reminder_instants: notification instants of a task (kind at|prayer|date; minute = local minute of the day; the due moment is always an instant with before_min 0; only instants strictly after now; ascending). normalize_group: group name cleanup. Rules in contracts/phase4_field.md section 8.",
                                  "constants": {"default_allday_reminder_min": DEFAULT_ALLDAY_REMINDER_MIN, "before_min": BEFORE_MIN_LIMIT, "before_max": BEFORE_MAX_LIMIT, "before_count": BEFORE_COUNT_LIMIT},
                                  "reminders": rcases, "groups": gcases})
    pe = {"dhuhr": 790, "asr": 1010}
    tk = lambda i, p, pr=0, g=None: {"id": i, "prayer": p, "priority": pr, "group": g}
    mc = [
        ("before the prayer block ends nothing is shown", 789, pe, [tk("a", "dhuhr")]),
        ("from the end of the block", 790, pe, [tk("a", "dhuhr"), tk("b", "asr")]),
        ("a prayer without a block today is never shown", 900, pe, [tk("a", "maghrib"), tk("b", None)]),
        ("order: priority, then group, no group last, then id", 1100, pe,
         [tk("t1", "dhuhr", 0), tk("t2", "asr", 3), tk("t3", "dhuhr", 0, "مشتريات"), tk("t4", "asr", 0, "أ"), tk("t5", "dhuhr", 0, "مشتريات")]),
        ("at most 5, the rest counted", 1100, pe, [tk("k%d" % i, "dhuhr") for i in range(8)]),
    ]
    mcases = [{"name": n, "now_min": nm, "prayer_end": pend, "tasks": ts, **tasks_for_moment(nm, pend, ts)} for n, nm, pend, ts in mc]
    mb = {c["name"]: c for c in mcases}
    assert mb["before the prayer block ends nothing is shown"]["ids"] == [] and mb["from the end of the block"]["ids"] == ["a"]
    assert mb["a prayer without a block today is never shown"]["ids"] == []
    assert mb["order: priority, then group, no group last, then id"]["ids"] == ["t2", "t4", "t3", "t5", "t1"]
    assert mb["at most 5, the rest counted"]["ids"] == ["k0", "k1", "k2", "k3", "k4"] and mb["at most 5, the rest counted"]["more"] == 3
    write("tasks_for_moment.json", {"description": "Round E. tasks_for_moment: the tasks of 'this moment' under the Now-and-next card. `tasks` are the OPEN tasks with remind_date = today; a task tied to a prayer shows from the end of that prayer's block until the day ends. Minutes since local midnight. See contracts/phase4_field.md section 8.",
                                    "constants": {"limit": MOMENT_TASKS_LIMIT}, "cases": mcases})


if __name__ == "__main__":
    main()
