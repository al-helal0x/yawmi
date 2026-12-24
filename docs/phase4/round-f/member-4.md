# مهمتك — العضو 4 (هاتف: محرك المراجعة) · الجولة و: محرك الحفظ

**السياق:** التطبيق سيدير حفظ القرآن ومراجعته بأرقام فقط (**لا نص قرآني إطلاقاً**). هذه الجولة منطق صرف دون واجهة أو تخزين.
**اقرأ أولاً:** `contracts/quran_memory.md`، ثم `tools/quran_reference.py`، ثم المتجهات المذكورة.

## المطلوب
1. `mobile/lib/features/quran/engine/quran_engine.dart`: الدوال `initial_s10, retrievability, grade_errors, next_s10, segment_state, plan_day` (بأسماء lowerCamelCase حسب عرف Dart) دوال صرفة بأعداد صحيحة، مطابقة لـ`quran_memory.json` و`quran_day_plan.json`.
2. `mobile/test/quran/engine/quran_engine_test.dart` يشغّل **كل** حالات المتجهين.
3. **تصحيح مؤجل (تحقق أولاً، وإن كان منجزاً فاكتب ذلك):** صفحة اليوم تمرّر `usableMin` و`now` إلى `suggestForGap` كي يُحسب «≈ N صفحة» من الفراغ القابل للاستعمال.

## معايير القبول
المتجهات كلها مطابقة. `flutter analyze` بلا `error` ولا `warning` و`flutter test` أخضر؛ وإن لم تشغّل Flutter فقل ذلك صراحةً.

## ما لا تلمسه
`contracts/` و`tools/` و`shared/` ومحرك اليوم والهجرات. لا جدول ولا اعتمادية جديدة.
