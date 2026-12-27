#!/usr/bin/env python3
"""Manager tool: reference for contracts/habits.md. Writes contracts/test_vectors/habits.json."""
import datetime as dt, json, pathlib

D = dt.date.fromisoformat
ONE = dt.timedelta(days=1)


def half_up(num, den):
    return (2 * num + den) // (2 * den)


def pct(done, expected):
    return half_up(100 * done, expected) if expected else None


def days(a, b):
    while a <= b:
        yield a
        a += ONE


def week_start(d, start_iso):
    return d - dt.timedelta(days=(d.isoweekday() - start_iso) % 7)


def values(habit, logs):
    """date -> value. Several live rows for one day: latest updated_at wins, then larger id."""
    best = {}
    for r in logs:
        if r["habit_id"] != habit["id"] or r["deleted"]:
            continue
        cur = best.get(r["date"])
        if cur is None or (r["updated_at"], r["id"]) > (cur["updated_at"], cur["id"]):
            best[r["date"]] = r
    return {D(k): r["value"] for k, r in best.items()}


def live(h):
    return h["active"] and not h["deleted"]


def done_days(h, logs):
    return {d for d, v in values(h, logs).items() if v >= h["target"] and d >= D(h["start_date"])}


def is_due(h, done, d, ws):
    if not live(h) or d < D(h["start_date"]):
        return False
    if h["freq"] == "daily":
        return True
    if h["freq"] == "days":
        return bool(h["days_mask"] & (1 << (d.isoweekday() - 1)))
    before = sum(1 for x in days(week_start(d, ws), d - ONE) if x in done)
    return d in done or before < h["weekly_count"]


def day_progress(habits, logs, date, ws):
    d = D(date)
    out = []
    for h in sorted(habits, key=lambda h: (h["sort_order"], h["id"])):
        done = done_days(h, logs)
        if is_due(h, done, d, ws):
            out.append({"id": h["id"], "done": d in done})
    n = sum(x["done"] for x in out)
    return {"items": out, "done": n, "total": len(out), "pct": pct(n, len(out))}


def habit_period(h, logs, start, end, today, ws):
    zero = {"done": 0, "expected": 0, "pct": None}
    if not live(h):
        return zero
    t = D(today)
    a, b = max(D(start), D(h["start_date"])), min(D(end), t)
    if a > b:
        return zero
    done = done_days(h, logs)
    n = e = 0
    if h["freq"] != "weekly":
        for d in days(a, b):
            if is_due(h, done, d, ws) and (d != t or d in done):
                e += 1
                n += d in done
    else:
        w, N = week_start(a, ws), h["weekly_count"]
        while w <= b:
            lo, hi = max(w, a), min(w + 6 * ONE, b)
            count = sum(1 for x in days(lo, hi) if x in done)
            if w <= t <= w + 6 * ONE:  # unfinished week: only the days before today are expected
                got = min(count, N)
                exp = max(half_up(N * (min(t, hi + ONE) - lo).days, 7), got)
            else:
                exp = half_up(N * ((hi - lo).days + 1), 7)
                got = min(count, exp)
            n, e, w = n + got, e + exp, w + 7 * ONE
    return {"done": n, "expected": e, "pct": pct(n, e)}


def period(habits, logs, start, end, today, ws):
    rows = [(h, habit_period(h, logs, start, end, today, ws)) for h in habits]
    n, e = sum(r["done"] for _, r in rows), sum(r["expected"] for _, r in rows)
    ranked = sorted((x for x in rows if x[1]["expected"]),
                    key=lambda x: (-x[1]["pct"], -x[1]["done"], x[0]["sort_order"], x[0]["id"]))
    return {"done": n, "expected": e, "pct": pct(n, e),
            "top": [{"id": h["id"], "pct": r["pct"]} for h, r in ranked[:3]]}


def weekday_pattern(h, logs, start, end, today, ws):
    """ISO weekday -> pct (null: nothing expected). Weekly habits have no usual days: null."""
    if h["freq"] == "weekly":
        return None
    out = {}
    for w in range(1, 8):
        done, t = done_days(h, logs), D(today)
        ds = [d for d in days(D(start), min(D(end), t))
              if d.isoweekday() == w and is_due(h, done, d, ws) and (d != t or d in done)]
        out[str(w)] = pct(sum(d in done for d in ds), len(ds))
    return out


def habit(id, **kw):
    base = dict(id=id, freq="daily", days_mask=0, weekly_count=0, target=1, sort_order=0,
                active=True, deleted=False, start_date="2026-12-01")
    return {**base, **kw}


def log(h, date, value=1, at="10:00:00", deleted=False, suffix=""):
    return dict(id=f"{h}-{date}{suffix}", habit_id=h, date=date, value=value,
                updated_at=f"{date}T{at}Z", deleted=deleted)


def build():
    habits = [
        habit("quran", sort_order=1),
        habit("water", sort_order=2, target=8),
        habit("sport", sort_order=3, freq="weekly", weekly_count=3),
        habit("study", sort_order=4, freq="days", days_mask=1 | 4, start_date="2026-12-10"),  # Mon, Wed
        habit("off", sort_order=5, active=False),
        habit("gone", sort_order=6, deleted=True),
    ]
    logs = [log("quran", f"2026-12-{d:02d}") for d in range(1, 26) if d not in (5, 17)]
    logs += [log("quran", "2026-12-17"), log("quran", "2026-12-17", 0, "12:00:00", suffix="-b")]
    logs += [log("water", "2026-12-24", 8), log("water", "2026-12-25", 7), log("water", "2026-12-26", 9)]
    logs += [log("sport", f"2026-12-{d:02d}") for d in (1, 2, 3, 4, 8, 14, 20, 22, 23)]
    logs += [log("study", "2026-12-14"), log("study", "2026-12-15"), log("study", "2026-12-21")]
    logs += [log("study", "2026-12-23", deleted=True)]
    today, ws = "2026-12-26", 7  # Saturday; week starts Sunday
    cases = []
    for date in ("2026-12-22", "2026-12-23", "2026-12-26", "2026-11-30"):
        cases.append({"fn": "day_progress", "args": {"date": date, "week_start": ws},
                      "expect": day_progress(habits, logs, date, ws)})
    for start, end, w in (("2026-12-20", "2026-12-26", 7), ("2026-12-01", "2026-12-31", 7),
                          ("2026-12-01", "2026-12-31", 6), ("2026-11-01", "2026-11-30", 7),
                          ("2026-12-26", "2026-12-26", 7),
                          ("2026-12-20", "2026-12-21", 7)):  # current week, period ends before today
        args = {"from": start, "to": end, "today": today, "week_start": w}
        cases.append({"fn": "period", "args": args, "expect": period(habits, logs, start, end, today, w)})
        for h in habits:
            cases.append({"fn": "habit_period", "args": {**args, "habit_id": h["id"]},
                          "expect": habit_period(h, logs, start, end, today, w)})
    for h in habits[:4]:
        args = {"habit_id": h["id"], "from": "2026-12-01", "to": "2026-12-31", "today": today, "week_start": ws}
        cases.append({"fn": "weekday_pattern", "args": args,
                      "expect": weekday_pattern(h, logs, "2026-12-01", "2026-12-31", today, ws)})
    return {"habits": habits, "logs": logs, "cases": cases}


if __name__ == "__main__":
    out = pathlib.Path(__file__).resolve().parents[1] / "contracts/test_vectors/habits.json"
    out.write_text(json.dumps(build(), ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("wrote", out.name)
