#!/usr/bin/env python3
"""Manager tool: reference for contracts/routine_insights.md. Writes contracts/test_vectors/round_m.json."""
import calendar, datetime as dt, json, pathlib, sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import habits_reference as H

D, ONE = H.D, H.ONE


def hhmm(m):
    return f"{m % 1440 // 60:02d}:{m % 60:02d}"


def minutes_of(s):
    return int(s[:2]) * 60 + int(s[3:])


def states(lst, logs, date):
    best = {}
    for r in logs:
        if r["list_id"] != lst["id"] or r["date"] != date or r["deleted"]:
            continue
        cur = best.get(r["step_id"])
        if cur is None or (r["updated_at"], r["id"]) > (cur["updated_at"], cur["id"]):
            best[r["step_id"]] = r
    return {k: v["state"] for k, v in best.items()}


def due(lst, d):
    return (lst["active"] and not lst["deleted"] and d >= D(lst["start_date"])
            and bool(lst["days_mask"] & (1 << (d.isoweekday() - 1))))


def routine_day(lst, logs, date, now):
    """now: 'HH:MM' on that date, or null."""
    st, t = states(lst, logs, date), minutes_of(lst["start_time"])
    steps, current, left = [], None, None
    for s in lst["steps"]["items"]:
        state = st.get(s["id"], "none")
        steps.append({"id": s["id"], "at": hhmm(t), "state": state})
        if state == "none" and current is None:
            current = s["id"]
            if now is not None:
                n = minutes_of(now)
                if t <= n < t + s["minutes"]:
                    left = t + s["minutes"] - n
        t += s["minutes"]
    return {"due": due(lst, D(date)), "steps": steps, "current": current, "left_min": left,
            "done": sum(x["state"] == "done" for x in steps), "total": len(steps), "end": hhmm(t)}


def routine_week(lst, logs, today, ws):
    t = D(today)
    a = H.week_start(t, ws)
    out = []
    for d in H.days(a, t):
        if due(lst, d):
            r = routine_day(lst, logs, d.isoformat(), None)
            out.append({"date": d.isoformat(), "done": r["done"], "total": r["total"]})
    return out


def year(habits, logs, y, today, ws):
    months = []
    for m in range(1, 13):
        end = dt.date(y, m, calendar.monthrange(y, m)[1])
        months.append(H.period(habits, logs, f"{y}-{m:02d}-01", end.isoformat(), today, ws)["pct"])
    have = [i for i, p in enumerate(months) if p is not None]
    best = max(have, key=lambda i: (months[i], i)) + 1 if have else None
    span = [have[0] + 1, have[-1] + 1] if len(have) > 1 else None
    return {"months": months, "best": best, "span": span}


def review(habits, logs, today, ws):
    t = D(today)
    a = H.week_start(t, ws)
    if t != a + 6 * ONE:
        a -= 7 * ONE
    start, end = a.isoformat(), (a + 6 * ONE).isoformat()
    total = H.period(habits, logs, start, end, today, ws)
    rows = [(h, H.habit_period(h, logs, start, end, today, ws)) for h in habits]
    rows = [(h, r) for h, r in rows if r["expected"]]
    key = lambda x: (-x[1]["pct"], -x[1]["done"], x[0]["sort_order"], x[0]["id"])
    row = lambda h, r: {"id": h["id"], "done": r["done"], "expected": r["expected"], "pct": r["pct"]}
    good = [row(h, r) for h, r in sorted(rows, key=key) if r["pct"] >= 80][:2]
    weak = None
    low = sorted((x for x in rows if x[1]["pct"] < 60), key=lambda x: (x[1]["pct"], x[0]["sort_order"], x[0]["id"]))
    if low:
        h, r = low[0]
        n = max(1, r["done"] - 1)
        size = h["weekly_count"] if h["freq"] == "weekly" else 7 if h["freq"] == "daily" else bin(h["days_mask"]).count("1")
        weak = {**row(h, r), "lower_to": n if n < size else None}
    return {"from": start, "to": end, "done": total["done"], "expected": total["expected"],
            "pct": total["pct"], "good": good, "weak": weak}


def week_stats(activities, today_week_of, ws):
    """activities carry local_date (the app derives it from started_at)."""
    a = H.week_start(D(today_week_of), ws)

    def rows(start):
        lo, hi = start.isoformat(), (start + 6 * ONE).isoformat()
        return [x for x in activities if not x["deleted"] and x["status"] == "done" and lo <= x["local_date"] <= hi]

    def groups(rs):
        g = {}
        for x in rs:
            k = "goal:" + x["goal_id"] if x["goal_id"] else "domain:" + x["domain"]
            g[k] = g.get(k, 0) + x["duration_min"]
        return [{"key": k, "minutes": v} for k, v in sorted(g.items(), key=lambda kv: (-kv[1], kv[0])) if v > 0]

    cur = rows(a)
    per = [sum(x["duration_min"] for x in cur if x["local_date"] == (a + i * ONE).isoformat()) for i in range(7)]
    top = None
    if max(per):
        d = (a + per.index(max(per)) * ONE).isoformat()
        top = {"date": d, "minutes": max(per), "group": groups([x for x in cur if x["local_date"] == d])[0]}
    return {"from": a.isoformat(), "total": sum(per), "previous": sum(x["duration_min"] for x in rows(a - 7 * ONE)),
            "days": per, "groups": groups(cur), "top_day": top}


def build():
    lst = dict(id="m", start_time="06:30", days_mask=127 - 32, start_date="2026-12-21", active=True, deleted=False,
               steps={"items": [dict(id=i, title=i, minutes=m) for i, m in (("fajr", 20), ("sport", 15), ("quran", 20), ("food", 10), ("bag", 10))]})
    night = {**lst, "id": "n", "start_time": "23:50"}

    def slog(step, date, state="done", at="06:00:00", suffix="", lid="m"):
        return dict(id=f"{lid}-{step}-{date}{suffix}", list_id=lid, step_id=step, date=date, state=state,
                    updated_at=f"{date}T{at}Z", deleted=False)

    slogs = [slog(s, "2026-12-24") for s in ("fajr", "sport", "quran", "food", "bag")]
    slogs += [slog("fajr", "2026-12-27"), slog("sport", "2026-12-27"), slog("quran", "2026-12-27"),
              slog("quran", "2026-12-27", "none", "07:00:00", "-b"), slog("food", "2026-12-27", "skipped")]
    habits = [H.habit("quran", sort_order=1, start_date="2026-10-01"),
              H.habit("water", sort_order=2, target=8),
              H.habit("sport", sort_order=3, freq="weekly", weekly_count=5),
              H.habit("study", sort_order=4, freq="days", days_mask=1 | 4)]
    logs = [H.log("quran", d.isoformat()) for d in H.days(D("2026-10-01"), D("2026-12-26")) if d.day % 4]
    logs += [H.log("water", f"2026-12-{d:02d}", 8) for d in range(20, 27) if d != 22]
    logs += [H.log("sport", f"2026-12-{d:02d}") for d in (21, 23, 24)]

    def act(i, date, minutes, domain="study", goal=None, status="done", deleted=False):
        return dict(id=i, local_date=date, duration_min=minutes, domain=domain, goal_id=goal, status=status, deleted=deleted)

    acts = [act("1", "2026-12-21", 120), act("2", "2026-12-21", 80, "reading", "g1"), act("3", "2026-12-23", 200, "quran"),
            act("4", "2026-12-24", 30, status="planned"), act("5", "2026-12-25", 40, deleted=True),
            act("6", "2026-12-15", 90), act("7", "2026-12-27", 25, "quran")]
    cases = []
    add = lambda fn, args, expect: cases.append({"fn": fn, "args": args, "expect": expect})
    for lid, date, now in (("m", "2026-12-27", "07:12"), ("m", "2026-12-27", "09:00"), ("m", "2026-12-27", None),
                           ("m", "2026-12-26", "06:30"), ("m", "2026-12-20", None), ("n", "2026-12-27", "23:55")):
        l = lst if lid == "m" else night
        add("routine_day", {"list_id": lid, "date": date, "now": now}, routine_day(l, slogs, date, now))
    for today, ws in (("2026-12-27", 7), ("2026-12-27", 6), ("2026-12-26", 7)):
        add("routine_week", {"list_id": "m", "today": today, "week_start": ws}, routine_week(lst, slogs, today, ws))
    for y, today in ((2026, "2026-12-27"), (2027, "2027-01-02")):
        add("year", {"year": y, "today": today, "week_start": 7}, year(habits, logs, y, today, 7))
    for today, ws in (("2026-12-26", 7), ("2026-12-27", 7), ("2026-12-27", 6)):
        add("review", {"today": today, "week_start": ws}, review(habits, logs, today, ws))
    for day, ws in (("2026-12-26", 7), ("2026-12-27", 7), ("2027-02-01", 6)):
        add("week_stats", {"date": day, "week_start": ws}, week_stats(acts, day, ws))
    return {"step_lists": [lst, night], "step_logs": slogs, "habits": habits, "habit_logs": logs,
            "activities": acts, "cases": cases}


if __name__ == "__main__":
    out = pathlib.Path(__file__).resolve().parents[1] / "contracts/test_vectors/round_m.json"
    out.write_text(json.dumps(build(), ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("wrote", out.name)
