#!/usr/bin/env python3
"""Merge member delivery zips into the master tree, enforcing ownership (OWNERSHIP.json).
usage: python tools/merge.py [--dry-run] yawmi-member-1-delivery.zip ...   (run from project root)"""
import sys, re, json, zipfile, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
own = json.loads((root / "OWNERSHIP.json").read_text(encoding="utf-8"))
dry = "--dry-run" in sys.argv
zips = [a for a in sys.argv[1:] if not a.startswith("--")]
NOTES = {"DELIVERY_NOTES.md", "DEPS_REQUEST.md", "CONTRACT_REQUEST.md"}
bad_total = 0
for z in zips:
    m = re.search(r"member-(\d)", pathlib.Path(z).name)
    if not m:
        print("!! cannot infer member number from", z); bad_total += 1; continue
    n = m.group(1); prefixes = own["members"][n]; ro = set(own["readonly"])
    ok, bad = [], []
    with zipfile.ZipFile(z) as zf:
        for info in zf.infolist():
            if info.is_dir(): continue
            name = info.filename
            while name.startswith("./"): name = name[2:]
            # tolerate a single top-level folder wrapper
            parts = name.split("/")
            if parts[0] == "yawmi" and len(parts) > 1: name = "/".join(parts[1:])
            if any(s in name for s in ("node_modules/", ".dart_tool/", "/build/", ".git/")): continue
            if name in NOTES:
                if not dry:
                    d = root / "docs" / "deliveries" / ("member-" + n); d.mkdir(parents=True, exist_ok=True)
                    (d / name).write_bytes(zf.read(info))
                ok.append(name + "  (notes)"); continue
            if name in ro or not any(name.startswith(p) for p in prefixes):
                bad.append(name); continue
            if not dry:
                t = root / name; t.parent.mkdir(parents=True, exist_ok=True); t.write_bytes(zf.read(info))
            ok.append(name)
    print(f"== member {n}: {len(ok)} accepted, {len(bad)} REJECTED ({z})")
    for b in bad: print("   REJECTED (outside ownership):", b)
    bad_total += len(bad)
print("DRY RUN - nothing written" if dry else "merge complete")
sys.exit(1 if bad_total else 0)
