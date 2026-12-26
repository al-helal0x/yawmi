#!/usr/bin/env python3
"""Manager tool: reference for «تأخرت» (contracts/today_v2.md §3). Writes contracts/test_vectors/late_shift.json."""
import json, pathlib

MIN_LEN = 10


def late_shift(blocks, now, delay):
    """blocks: {id,start,end,fixed,status} in minutes of the day. Returns {changes, no_fit}."""
    live = sorted((b for b in blocks if b["status"] == "planned" and b["end"] > now), key=lambda b: (b["start"], b["id"]))
    walls = [b["start"] for b in live if b["fixed"]]
    changes, no_fit, cursor, first = [], [], 0, True
    for b in live:
        if b["fixed"]:
            cursor = max(cursor, b["end"])
            continue
        start = max(b["start"] + (delay if first else 0), cursor)
        first = False
        end = start + b["end"] - b["start"]
        wall = min((w for w in walls if w >= b["start"]), default=24 * 60)
        end = min(end, wall)
        if end - start < MIN_LEN:
            no_fit.append(b["id"])
            continue
        if (start, end) != (b["start"], b["end"]):
            changes.append({"id": b["id"], "start": start, "end": end})
        cursor = end
    return {"changes": changes, "no_fit": no_fit}


def blk(i, start, end, fixed=False, status="planned"):
    return {"id": i, "start": start, "end": end, "fixed": fixed, "status": status}


CASES = [
    ("current block shrinks before a fixed one", [blk("review", 825, 885), blk("bus", 885, 1005, True), blk("read", 1230, 1260)], 830, 30),
    ("contiguous flexible blocks move together", [blk("a", 600, 660), blk("b", 660, 720)], 610, 15),
    ("a gap absorbs the delay", [blk("a", 600, 660), blk("b", 720, 750)], 600, 30),
    ("too little room before the fixed block", [blk("a", 600, 640), blk("prayer", 640, 670, True)], 600, 35),
    ("done, skipped and past blocks are ignored", [blk("old", 400, 460), blk("d", 600, 660, status="done"), blk("s", 660, 690, status="skipped"), blk("a", 700, 730)], 650, 10),
    ("only fixed blocks", [blk("class", 540, 660, True)], 500, 30),
    ("push into the following flexible after a fixed block", [blk("a", 600, 660), blk("class", 700, 760, True), blk("b", 760, 790)], 600, 60),
]

if __name__ == "__main__":
    out = [{"name": n, "blocks": b, "now": now, "delay": d, "expect": late_shift(b, now, d)} for n, b, now, d in CASES]
    path = pathlib.Path(__file__).resolve().parent.parent / "contracts/test_vectors/late_shift.json"
    path.write_text(json.dumps({"min_len": MIN_LEN, "cases": out}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    for c in out:
        print(c["name"], "->", c["expect"])
