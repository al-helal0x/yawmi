#!/usr/bin/env python3
"""Manager check: does a member delivery stay inside the member's paths?
usage: python tools/check_ownership.py N path/to/yawmi-member-N-phase4-delivery.zip
Exit code 1 if any file is outside the member's prefixes or is read-only (OWNERSHIP.json)."""
import sys, json, zipfile, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
if len(sys.argv) != 3 or sys.argv[1] not in list("12345678"):
    sys.exit("usage: python tools/check_ownership.py N delivery.zip")
n, zp = sys.argv[1], sys.argv[2]
own = json.loads((root / "OWNERSHIP.json").read_text(encoding="utf-8"))
prefixes, ro = own["members"][n], set(own["readonly"])
NOTES = {"DELIVERY_NOTES.md", "DEPS_REQUEST.md", "CONTRACT_REQUEST.md"}
bad, ok = [], 0
with zipfile.ZipFile(zp) as z:
    for name in z.namelist():
        if name.endswith("/"): continue
        if name in NOTES: continue
        if name in ro or not any(name.startswith(p) for p in prefixes): bad.append(name)
        else: ok += 1
print(f"member {n}: {ok} files inside the owned paths, {len(bad)} outside.")
for b in bad: print("  OUTSIDE:", b)
sys.exit(1 if bad else 0)
