# مهمتك — العضو 2 (ويب: محرك المراجعة) · الجولة و: محرك الحفظ

**السياق:** التطبيق سيدير حفظ القرآن ومراجعته بأرقام فقط (**لا نص قرآني إطلاقاً**). هذه الجولة منطق صرف دون واجهة أو تخزين.
**اقرأ أولاً:** `contracts/quran_memory.md`، ثم `tools/quran_reference.py`، ثم المتجهات المذكورة.

## المطلوب
1. `web/src/features/quran/engine/quranEngine.ts`: الدوال `initialS10, retrievability, gradeErrors, nextS10, segmentState, planDay` دوال صرفة بأعداد صحيحة، مطابقة لـ`quran_memory.json` و`quran_day_plan.json`.
2. `web/src/features/quran/engine/quranEngine.test.ts` يشغّل **كل** حالات المتجهين.
3. **تصحيح مؤجل (تحقق أولاً، وإن كان منجزاً فاكتب ذلك):** صفحة اليوم تمرّر `usableMin` و`now` إلى `suggestForGap` كي يُحسب «≈ N صفحة» من الفراغ القابل للاستعمال.

## معايير القبول
المتجهات كلها مطابقة. `npm run typecheck` بلا أخطاء و`npm test` أخضر.

## ما لا تلمسه
`contracts/` و`tools/` و`shared/` ومحرك اليوم والهجرات. لا جدول ولا اعتمادية جديدة.
