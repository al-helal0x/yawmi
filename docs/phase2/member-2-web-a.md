# المرحلة 2 — العضو 2 (الويب أ)
اقرأ: `contracts/algorithms.md` (§5 و§6 الجديدان)، `contracts/backup_format.md`، متجهات `test_vectors/free_gaps_fixed_bedtime.json` و`backup_*.json`. الحقول الجديدة اختيارية في TS (`undefined` = الافتراضي؛ الثوابت في `@/shared/constants/phase2`).

## المهام
1. [ ] **المحرك**: ربط الأحداث بالصلاة (`anchor_prayer`/`anchor_offset_min`) في `resolveDay`، ونهاية اليوم بحسب `target_bedtime` في `dayBounds`. اختبارات تشمل `free_gaps_fixed_bedtime.json` (الكتل والفجوات الثلاث بالضبط) + الحالات: بلا صلاة متاحة، `target_bedtime` بعد منتصف الليل، الحدث `skipped`.
2. [ ] **EventForm**: خيار «اربط بوقت الصلاة»: اختيار الصلاة + إزاحة بالدقائق (±)، يعرض الوقت الناتج فوراً، ويخزّن `starts_at/ends_at` المحسوبة (راجع §5). وعلامة صغيرة على الكتلة في اليوم («الفجر + 15»).
3. [ ] **الإعدادات**: قسم «النوم»: `target_bedtime`، `bedtime_tolerance_min`، `target_wake_time`، `wake_tolerance_min` (مع التحقق HH:MM والمدى 5–180)، وخطوة اختيارية في onboarding. حدّث `settingsDraft`/`useSettings` والاختبارات.
4. [ ] **النسخ الاحتياطي** في `features/settings/backup/` (ملفات مقترحة: `parseBackup.ts`، `planImport.ts`، `applyImport.ts`، `csv.ts`، `BackupSection.tsx`): تصدير JSON كامل (عبر `export-data`، وفي Demo من الذاكرة) وCSV لكل جدول، واستيراد JSON + CSV للأفكار مع **المعاينة ثم التأكيد ثم التقرير** حرفياً كما في `backup_format.md`. بلا اعتماديات جديدة. اختبارات تمر على `backup_sample.json` وتطابق `backup_import_expected.json` بالضبط.
5. [ ] صفحة اليوم: علامة «موعد النوم» عند نهاية اليوم إن حُدّد.
## معايير القبول
`npm run typecheck` و`npm test` نظيفان؛ في Demo: صدّر ثم استورد في جلسة جديدة فتعود البيانات؛ حدث مرتبط بالمغرب−30 يتحرك عند تغيير التاريخ/الموقع.
## ممنوع
تعديل `shared/**` أو `router.tsx`؛ واستدعاء `sleepAdherence` (يملكها العضو 3).
