import json, pathlib
d = pathlib.Path(__file__).parent
a = json.loads((d / "ts_out.json").read_text(encoding="utf-8")); b = json.loads((d / "dart_out.json").read_text(encoding="utf-8"))
cases = json.loads((d / "cases.json").read_text(encoding="utf-8"))
bad = [i for i, (x, y) in enumerate(zip(a, b)) if x != y]
print(f"cases={len(a)} non-empty={sum(1 for x in a if x)} MISMATCHES={len(bad)}")
for i in bad[:5]: print(" gap", cases[i]["gap"], "\n  web :", a[i], "\n  dart:", b[i])
raise SystemExit(1 if bad or len(a) != len(b) else 0)
