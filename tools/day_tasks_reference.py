#!/usr/bin/env python3
"""Manager tool: reference for tasksOfDay (contracts/today_v2.md §4, §6). Writes contracts/test_vectors/day_tasks.json."""
import json, pathlib

TODAY, TOMORROW, FAR = "2026-12-30", "2026-12-31", "2027-01-04"


def noon(day):
    """Midday UTC: the same local date in every zone within 11 hours of UTC."""
    return day + "T12:00:00Z"


def due(t):
    return t["remind_date"] or (t["remind_at"][:10] if t["remind_at"] else None)


def tasks_of_day(tasks, day, today):
    if day < today:
        return {"open": [], "done": []}
    live = [t for t in tasks if t["kind"] == "task" and not t["deleted"]]
    opened = [t for t in live if t["status"] in ("inbox", "active") and due(t) == day]
    opened.sort(key=lambda t: t["id"])
    opened.sort(key=lambda t: t["created_at"], reverse=True)
    opened.sort(key=lambda t: t["priority"] < 3)
    done = []
    for t in live:
        if t["status"] != "done":
            continue
        ticked, d = t["updated_at"][:10], due(t)
        if d == day or (day == today and ticked == today and (d is None or d < today)):
            done.append(t)
    done.sort(key=lambda t: t["id"])
    done.sort(key=lambda t: t["updated_at"], reverse=True)
    return {"open": [t["id"] for t in opened],
            "done": [{"id": t["id"], "early": due(t) == day and t["updated_at"][:10] < day} for t in done]}


def task(i, date=TODAY, status="active", priority=0, created="2026-12-01", updated="2026-12-01", at=None, kind="task", deleted=False):
    return {"id": i, "kind": kind, "status": status, "priority": priority, "remind_date": date,
            "remind_at": noon(at) if at else None, "created_at": noon(created), "updated_at": noon(updated), "deleted": deleted}


SET = [
    task("open-old", FAR, created="2026-12-02"), task("open-new", FAR, created="2026-12-03", status="inbox"),
    task("open-urgent", FAR, priority=3), task("open-timed", None, at=FAR, created="2026-12-04"),
    task("done-early", FAR, status="done", updated="2026-12-28"), task("done-early-today", FAR, status="done", updated=TODAY),
    task("deleted", FAR, deleted=True), task("idea", FAR, kind="other"), task("archived", FAR, status="archived"),
    task("tm-open", TOMORROW), task("tm-done", TOMORROW, status="done", updated=TODAY),
    task("today-open"), task("today-done", status="done", updated=TODAY),
    task("today-done-early", status="done", updated="2026-12-27"),
    task("late-open", "2026-12-20"), task("late-done-today", "2026-12-20", status="done", updated=TODAY),
    task("undated-done-today", None, status="done", updated=TODAY),
    task("undated-done-before", None, status="done", updated="2026-12-29"), task("undated-open", None),
]

CASES = [("a far day: open and done, timed tasks included", FAR, TODAY), ("tomorrow", TOMORROW, TODAY),
         ("today: early, today's, late and undated ticks", TODAY, TODAY), ("the far day has become today", FAR, FAR),
         ("an empty day", "2027-02-01", TODAY), ("a day before today", "2026-12-29", TODAY)]


if __name__ == "__main__":
    out = {"tasks": SET, "cases": [{"name": n, "day": d, "today": t, "expected": tasks_of_day(SET, d, t)} for n, d, t in CASES]}
    path = pathlib.Path(__file__).resolve().parent.parent / "contracts/test_vectors/day_tasks.json"
    path.write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(path)
