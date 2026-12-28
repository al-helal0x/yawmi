#!/usr/bin/env python3
"""Manager check: regenerate everything and fail if a generated file differs from the committed/working one.
usage (project root): python tools/check_generated.py
Same logic as the CI job `generated`, runnable locally (no GitHub needed)."""
import subprocess, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
PATHS = ["contracts/", "supabase/migrations", "web/src/shared", "mobile/lib/shared"]

def run(*cmd):
    r = subprocess.run(cmd, cwd=root, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return r.returncode, r.stdout + r.stderr

def snapshot():
    # content of every generated file, ignoring CR at end of lines
    snap = {}
    for base in PATHS:
        for f in sorted((root / base).rglob("*")):
            if f.is_file() and "__pycache__" not in f.parts:
                snap[f.relative_to(root).as_posix()] = f.read_bytes().replace(b"\r\n", b"\n")
    return snap

before = snapshot()
for script in ("build/generate_contracts.py", "tools/phase3_reference.py", "tools/phase4_reference.py", "tools/quran_reference.py", "tools/sync_reference.py"):
    code, out = run(sys.executable, script)
    if code != 0:
        print(f"FAIL: {script} exited with {code}\n{out}")
        sys.exit(1)
after = snapshot()
changed = sorted(k for k in after if before.get(k) != after[k])
added = sorted(k for k in after if k not in before)
if changed or added:
    print("FAIL: generated files differ from the ones on disk (do not edit them by hand; edit build/spec.py or the reference and regenerate):")
    for k in changed + added: print("  ", k)
    sys.exit(1)
code, out = run(sys.executable, "tools/parse_quran_plan.py", "--check")
if code != 0:
    print("FAIL: " + out.strip())
    sys.exit(1)
# The imported Quran text must stay byte for byte as verified (contracts/quran_reader.md).
import hashlib
with open("contracts/quran_text.sha256", encoding="ascii") as f:
    want = f.read().strip()
for rel in ("web/public/quran/quran-uthmani.txt", "mobile/assets/quran/quran-uthmani.txt"):
    with open(rel, "rb") as f:
        if hashlib.sha256(f.read()).hexdigest() != want:
            print(f"FAIL: the Quran text was changed: {rel}")
            sys.exit(1)
print("OK: generators are stable (no generated file changed).")
