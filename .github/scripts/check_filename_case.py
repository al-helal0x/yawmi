#!/usr/bin/env python3
"""يفشل إن وُجد في مجلد واحد ملفان (أو مجلدان) اسماهما الأساسيان يختلفان في حالة الأحرف فقط،
مثل QuickLog.tsx و quickLog.ts أو Shared/ و shared/.

لماذا: لينكس يعدّهما اسمين مختلفين فلا ينكسر شيء، أما ويندوز وmacOS (حالة الأحرف لا تُميَّز) فيُخطئ
المستورِد بين الملفين وينكسر tsc/المحرّر. الاسم الأساسي = الاسم بلا آخر امتداد (QuickLog.test.tsx ← QuickLog.test).

لا يُعدّ تصادماً: ملفان بالاسم الأساسي نفسه تماماً وامتداد مختلف (Button.tsx و Button.css)؛ المحظور اختلاف الحالة فقط.
الاستعمال: python .github/scripts/check_filename_case.py [الجذر]   (يقرأ git ls-files إن وُجد مستودع، وإلا يمشي على المجلدات)
"""
import os
import subprocess
import sys
from collections import defaultdict

SKIP_DIRS = {".git", "node_modules", ".dart_tool", "dist", "__pycache__", ".gradle", "Pods", "build"}
# استثناءات مقصودة (مسار مجلد نسبي → أسماء أساسية بحروفها الصغيرة). فارغة عمداً؛ أضف هنا فقط بقرار موثَّق.
ALLOW: dict[str, set[str]] = {}


def tracked_files(root: str) -> list[str]:
    try:
        out = subprocess.run(["git", "-C", root, "ls-files", "-z"], capture_output=True, check=True).stdout
        files = [p for p in out.decode("utf-8").split("\0") if p]
        if files:
            return files
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    found = []
    for base, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for n in names:
            found.append(os.path.relpath(os.path.join(base, n), root).replace(os.sep, "/"))
    return found


def stem(name: str) -> str:
    return name.rsplit(".", 1)[0] if "." in name.lstrip(".") else name


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    files = tracked_files(root)

    # مجلد → {الاسم الأساسي بحروف صغيرة: {الأشكال الفعلية}}
    entries: dict[str, dict[str, set[str]]] = defaultdict(lambda: defaultdict(set))
    dirs_seen: dict[str, dict[str, set[str]]] = defaultdict(lambda: defaultdict(set))
    for f in files:
        parts = f.split("/")
        for i in range(len(parts) - 1):                      # المجلدات الوسيطة: Shared/ مقابل shared/
            parent = "/".join(parts[:i])
            dirs_seen[parent][parts[i].lower()].add(parts[i])
        parent = "/".join(parts[:-1])
        entries[parent][stem(parts[-1]).lower()].add(stem(parts[-1]))

    problems = []
    for parent, groups in entries.items():
        for low, variants in groups.items():
            if len(variants) > 1 and low not in ALLOW.get(parent, set()):
                names = sorted(n for n in files if "/".join(n.split("/")[:-1]) == parent and stem(n.split("/")[-1]).lower() == low)
                problems.append(f"{parent or '.'}: " + "  ≠  ".join(names))
    for parent, groups in dirs_seen.items():
        for low, variants in groups.items():
            if len(variants) > 1:
                problems.append(f"{parent or '.'}: مجلدان بحالة أحرف مختلفة: " + "  ≠  ".join(sorted(variants)))

    if problems:
        print("تصادم أسماء بحالة الأحرف (لا يظهر على لينكس وينكسر على ويندوز/macOS):")
        for p in sorted(set(problems)):
            print("  -", p)
        print("::error::أعد تسمية أحد الملفين/المجلدين بحيث يختلف اسمه الأساسي بأكثر من حالة الأحرف.")
        return 1
    print(f"OK: لا تصادم في حالة الأحرف بين {len(files)} ملفاً.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
