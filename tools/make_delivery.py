#!/usr/bin/env python3
"""Member helper: package ONLY the files you own into yawmi-member-N-phase4-delivery.zip.
usage (from the project root):   python tools/make_delivery.py N
Includes: every file under your writable prefixes (OWNERSHIP.json) + DELIVERY_NOTES.md / DEPS_REQUEST.md / CONTRACT_REQUEST.md if present in the root.
Skips: read-only files, node_modules, .dart_tool, build outputs, caches."""
import sys, json, zipfile, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
if len(sys.argv) != 2 or sys.argv[1] not in "12345678":
    sys.exit("usage: python tools/make_delivery.py N   (N = your member number 1..5)")
n = sys.argv[1]
own = json.loads((root / "OWNERSHIP.json").read_text(encoding="utf-8"))
prefixes, ro = own["members"][n], set(own["readonly"])
SKIP = ("node_modules/", ".dart_tool/", "/dist/", "__pycache__/", ".git/", ".tsbuildinfo", ".pyc", "/build/")
files = []
for p in sorted(root.rglob("*")):
    if not p.is_file(): continue
    rel = p.relative_to(root).as_posix()
    if any(s in "/" + rel for s in SKIP) or rel in ro: continue
    if any(rel.startswith(x) for x in prefixes): files.append(rel)
notes = [x for x in ("DELIVERY_NOTES.md", "DEPS_REQUEST.md", "CONTRACT_REQUEST.md") if (root / x).exists()]
out = root.parent / f"yawmi-member-{n}-phase4-delivery.zip"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for rel in files + notes: z.write(root / rel, rel)
print(f"member {n}: {len(files)} files + {len(notes)} notes -> {out}")
if "DELIVERY_NOTES.md" not in notes: print("WARNING: no DELIVERY_NOTES.md in the project root - write it before sending.")
