#!/usr/bin/env python3
"""Manager tool: generate the member packs AND messages for a round, straight from a git tag (single source of truth).
usage (project root, working tree clean):
    python tools/make_member_packs.py [--tag phase4-base] [--round B] [--deadline "..."] [--out DIR]
Output (default ..\\yawmi-phase4-packs\\round-b\\):
    yawmi-phase4-member-N-pack.zip   the tag's tree minus stale material, plus START_HERE_PHASE4.md (the message) and PACK_STAMP.txt
    member-N-message.md              the same message as a separate file (to paste in the chat)
    MANIFEST.txt                     tag, commit, tree hash, file counts
Nothing is written by hand: tasks live in docs/phase4/round-<r>/member-N.md, the common text in docs/phase4/COMMON.md."""
import argparse, json, pathlib, subprocess, sys, tempfile, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ROLES = {
    "1": "الخلفية (Supabase)",
    "2": "الويب: الجدول والصلاة والإعدادات",
    "3": "الويب: الأماكن والأهداف والتقارير",
    "4": "الهاتف: الجدول والصلاة والإعدادات",
    "5": "الهاتف: الأماكن والأهداف والإحصاءات",
    "6": "قاعدة البيانات: الاختبارات وفحص السحابة",
    "7": "التكامل المستمر والنشر (GitHub Actions)",
    "8": "الدوال السحابية وأدلة النشر والتشخيص",
}
ROUND_TITLES = {"B": "المحركات", "C": "الواجهات", "D": "المؤقت واقتراحات العادة وتصحيحات", "E": "الوضع الميداني والأهداف بالصفحات", "F": "محرك حفظ القرآن", "G": "واجهة حفظ القرآن", "H": "الترتيب الجديد والمصحف", "I": "يومك", "J": "مطابقة التصميم", "K": "المهام لأي يوم", "L": "العادات", "M": "الروتين والسنة والمراجعة والإحصاءات", "N": "المصحف", "O": "الحفظ اليومي", "R": "المزامنة الآمنة"}
NEW_MEMBER_NOTE = ("**أنت عضو جديد في المشروع**: لم تعمل فيه من قبل، فلا تفترض معرفة سابقة ولا ترجع لأي رسالة أو حزمة قبل هذه. "
                   "عمل «الخلفية» في الجولة هـ تأخر، فقُسِّم على ثلاثة أعضاء جدد (6 و7 و8) بمسارات منفصلة لا تتقاطع. الحزمة هي **المشروع كاملاً بآخر حالة** "
                   "(الوضع الميداني والأهداف بالصفحات والمهام والمزامنة مدمجة ومعمول بها على هاتف المالك)، وليست الحالة القديمة. "
                   "اقرأ `README.md` أولاً ثم `contracts/phase4_field.md` (الأقسام 1 و9) ثم مهمتك. ابنِ فقط ما في مهمتك أدناه.")
ROUND_NOTES = {
    "R": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. موضوعها **حماية المزامنة** (`contracts/sync_v2.md`) على الهاتف. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "O": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة N، **بمنصّتك وحدها**. موضوعها **الحفظ اليومي** (`contracts/hifz_daily.md`) دون تغيير في قاعدة البيانات. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "N": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة M، **بمنصّتك وحدها**. موضوعها **المصحف** (`contracts/mushaf.md`) دون تغيير في قاعدة البيانات. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "M": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة L، **بمنصّتك وحدها**. موضوعها `contracts/routine_insights.md`. الجدولان والمزامنة والأنواع جاهزة في الأساس. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "L": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة K، **بمنصّتك وحدها**. موضوعها **العادات** (`contracts/habits.md`). الجدولان والمزامنة والأنواع جاهزة في الأساس. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "K": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة J، **بمنصّتك وحدها**. موضوعها **المهام لأي يوم قادم وإنجازها مسبقاً** (`contracts/today_v2.md` §4 و§6) دون تغيير في قاعدة البيانات. تُنفَّذ أقسام مهمتك **واحداً في كل رد**.",
    "J": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة I، **بمنصّتك وحدها**. موضوعها **مطابقة الشكل لشاشات `design/screens/`** (`contracts/visual_style.md`) دون أي تغيير في المنطق أو القاعدة. مهمتك أربعة أقسام تنفَّذ **واحداً في كل رد**.",
    "I": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة H، **بمنصّتك وحدها**. موضوعها **يومك** (`contracts/today_v2.md`) دون تغيير في قاعدة البيانات. مهمتك أربعة أقسام تنفَّذ **واحداً في كل رد**.",
    "H": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي المشروع بعد دمج الجولة G، **بمنصّتك وحدها**. مهمتك أربعة أقسام تنفَّذ **واحداً في كل رد**. موضوعها **ترتيب التطبيق والإعدادات** (`contracts/navigation_ui.md`) و**المصحف وشاشات القرآن** (`contracts/quran_reader.md`) دون تغيير في قاعدة البيانات. ابنِ فقط ما في مهمتك أدناه.",
    "B": "**ابدأ من الصفر.** هذه الرسالة جديدة كلياً وتُلغي كل ما وصلك سابقاً عن المرحلة 4 (رسائل أو حزماً أو عقوداً أو مهاماً أو رقعاً). لا تُسلِّم ولا تبنِ على أي شيء من ذلك. الحزمة المرفقة هي **المشروع كاملاً** بعد دمج المراحل السابقة كلها (فيها عملك السابق)، وكل عمل المرحلة 4 يبدأ منها.",
    "D": "**جولة جديدة مستقلة.** جولاتك السابقة قُبلت ودُمجت وعملك فيها داخل الحزمة، وهذه الرسالة تُلغي رسائل الجولات السابقة وحزمها فلا تعد إليها. الحزمة هي **المشروع كاملاً** كما يعمل الآن على هاتف المالك (نسخة APK مثبَّتة عنده). ابنِ فقط ما في مهمتك أدناه.",
    "E": "**جولة جديدة مستقلة.** جولتك السابقة (د) قُبلت ودُمجت، وهذه الرسالة تُلغي رسائل الجولات السابقة وحزمها فلا تعد إليها. الحزمة هي **المشروع كاملاً** كما يعمل الآن على هاتف المالك. موضوع الجولة: **الوضع الميداني** (يسأل التطبيق عمّا حدث فعلاً) و**الأهداف بالصفحات** و**مهام ذات موعد وتذكير قبل الموعد وتجميعها** و**موثوقية المزامنة وتشخيصها**، وكل تفاصيله في `contracts/phase4_field.md` (قرار المالك: السؤال يشمل كل الكتل). **لا جدول جديد**: الهجرة `0013` أعمدة إضافية فقط. ابنِ فقط ما في مهمتك أدناه.",
    "F": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي **المشروع كاملاً** بعد دمج الجولة هـ. موضوعها **محرك حفظ القرآن ومراجعته** (`contracts/quran_memory.md`): منطق صرف ومتجهات، بلا جدول ولا هجرة ولا واجهة. ابنِ فقط ما في مهمتك أدناه.",
    "G": "**جولة جديدة مستقلة.** رسائل الجولات السابقة وحزمها لا تعود سارية. الحزمة هي **المشروع كاملاً** بعد دمج الجولة و. موضوعها **واجهة حفظ القرآن** (`contracts/quran_ui.md`): الجداول والمزامنة والمحرك جاهزة في الأساس. ابنِ فقط ما في مهمتك أدناه.",
    "C": "**جولة جديدة مستقلة.** جولتك السابقة (المحركات) **قُبلت ودُمجت** وهي داخل الحزمة المرفقة، وهذه الرسالة تُلغي رسالتها وحزمتها فلا تعد إليهما. الحزمة هي **المشروع كاملاً** بعد دمج عمل الأعضاء الخمسة، وكل عمل هذه الجولة يبدأ منها. ابنِ فقط ما في مهمتك أدناه.",
}
# stale or manager-only material that must not confuse members (the tag keeps it; the pack does not)
EXCLUDE_PREFIXES = ("docs/phase2/", "docs/deliveries/", "docs/members/", "docs/phase4/COMMON.md")
EXCLUDE_FILES = {"START_HERE_PHASE2.md", "PHASE2_OVERLAY_README.txt", "MASTER_README.md", "docs/MANAGER_GUIDE.md",
                 "docs/MERGE_REPORT.md", "docs/INTEGRATION_CHECKLIST.md", "tools/merge.py",
                 "tools/make_member_packs.py", "tools/check_all.bat", "tools/check_generated.py", "tools/check_ownership.py"}


def git(*args):
    r = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed:\n{r.stderr}")
    return r.stdout.strip()


def owned_block(own, n):
    lines = [f"- `{p}`" for p in own["members"][n]]
    lines.append("")
    lines.append("**للقراءة فقط (لا تعدّلها):** " + "، ".join(f"`{p}`" for p in own["readonly"]))
    return "\n".join(lines)


# round H: each UI member gets their own platform only (smaller packs)
PLATFORM_SKIP = {"r": {"4": ("web/",)}, "o": {"3": ("mobile/", "supabase/"), "5": ("web/", "supabase/")}, "n": {"3": ("mobile/", "supabase/"), "5": ("web/", "supabase/")}, "m": {"3": ("mobile/", "supabase/"), "5": ("web/", "supabase/")}, "l": {"3": ("mobile/", "supabase/"), "5": ("web/", "supabase/")}, "k": {"2": ("mobile/", "supabase/"), "3": ("mobile/", "supabase/"), "4": ("web/", "supabase/"), "5": ("web/", "supabase/")}, "j": {"2": ("mobile/", "supabase/"), "3": ("mobile/", "supabase/"), "4": ("web/", "supabase/"), "5": ("web/", "supabase/")}, "i": {"2": ("mobile/", "supabase/"), "3": ("mobile/", "supabase/"), "4": ("web/", "supabase/"), "5": ("web/", "supabase/")}, "h": {"2": ("mobile/", "supabase/"), "3": ("mobile/", "supabase/"), "4": ("web/", "supabase/"), "5": ("web/", "supabase/")}}


def excluded(rel, n, round_lc):
    if rel.startswith(PLATFORM_SKIP.get(round_lc, {}).get(n, ())):
        return True
    if rel in EXCLUDE_FILES or rel.startswith(EXCLUDE_PREFIXES):
        return True
    # other members' task files are not shown to this member
    parts = rel.split("/")
    if len(parts) == 4 and parts[:2] == ["docs", "phase4"] and parts[2].startswith("round-") and parts[3].startswith("member-"):
        return not (parts[2] == f"round-{round_lc}" and parts[3] == f"member-{n}.md")
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", default="phase4-base")
    ap.add_argument("--round", default="B")
    ap.add_argument("--deadline", default="الأربعاء 23 ديسمبر 2026")
    ap.add_argument("--out", default=None)
    ap.add_argument("--members", default="12345", help="member numbers to build, e.g. 678 (default 12345)")
    ap.add_argument("--allow-dirty", action="store_true", help="skip the clean working tree check (not recommended)")
    a = ap.parse_args()
    rnd, rnd_lc = a.round.upper(), a.round.lower()
    if not a.allow_dirty and git("status", "--porcelain", "--untracked-files=no"):
        sys.exit("The working tree has uncommitted changes. Commit and tag first (packs come from the TAG, not from the folder).")
    commit = git("rev-parse", "--short=12", f"{a.tag}^{{commit}}")
    tree = git("rev-parse", "--short=12", f"{a.tag}^{{tree}}")
    own = json.loads((ROOT / "OWNERSHIP.json").read_text(encoding="utf-8"))
    out = pathlib.Path(a.out) if a.out else ROOT.parent / "yawmi-phase4-packs" / f"round-{rnd_lc}"
    out.mkdir(parents=True, exist_ok=True)

    def show(path):  # file content as stored in the tag
        return git("show", f"{a.tag}:{path}")

    common = show("docs/phase4/COMMON.md")
    with tempfile.TemporaryDirectory() as tmp:
        base_zip = pathlib.Path(tmp) / "base.zip"
        git("archive", "--format=zip", "-o", str(base_zip), a.tag)
        manifest = [f"tag={a.tag}", f"commit={commit}", f"tree={tree}", f"round={rnd}", f"deadline={a.deadline}"]
        for n in a.members:
            task_path = f"docs/phase4/round-{rnd_lc}/member-{n}.md"
            try:
                task = show(task_path)
            except SystemExit:
                sys.exit(f"missing {task_path} in tag {a.tag}")
            msg = common
            for k, v in {"{{N}}": n, "{{ROLE}}": ROLES[n], "{{ROUND}}": rnd, "{{ROUND_LC}}": rnd_lc,
                         "{{ROUND_TITLE}}": ROUND_TITLES.get(rnd, ""), "{{ROUND_NOTE}}": NEW_MEMBER_NOTE if int(n) > 5 else ROUND_NOTES.get(rnd, ROUND_NOTES["B"]), "{{TAG}}": a.tag, "{{COMMIT}}": commit,
                         "{{TREE}}": tree, "{{DEADLINE}}": a.deadline, "{{OWNED}}": owned_block(own, n), "{{TASK}}": task}.items():
                msg = msg.replace(k, v)
            if "{{" in msg:
                sys.exit(f"unresolved placeholder in the message of member {n}")
            stamp = f"tag: {a.tag}\ncommit: {commit}\ntree: {tree}\nround: {rnd}\nmember: {n}\n"
            (out / f"member-{n}-message.md").write_text(msg, encoding="utf-8")
            pack = out / f"yawmi-phase4-member-{n}-pack.zip"
            kept = 0
            with zipfile.ZipFile(base_zip) as zin, zipfile.ZipFile(pack, "w", zipfile.ZIP_DEFLATED) as zout:
                for info in zin.infolist():
                    if info.is_dir() or excluded(info.filename, n, rnd_lc):
                        continue
                    zout.writestr(info, zin.read(info.filename))
                    kept += 1
                zout.writestr("START_HERE_PHASE4.md", msg)
                zout.writestr("PACK_STAMP.txt", stamp)
            manifest.append(f"member {n}: {kept} files -> {pack.name}")
            print(f"member {n}: {kept} files -> {pack}")
        (out / "MANIFEST.txt").write_text("\n".join(manifest) + "\n", encoding="utf-8")
    print(f"\nstamp: tag {a.tag} | commit {commit} | tree {tree}\nfolder: {out}")


if __name__ == "__main__":
    main()
