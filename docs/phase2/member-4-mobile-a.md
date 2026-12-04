# المرحلة 2 — العضو 4 (الهاتف أ)
اقرأ: `contracts/algorithms.md` §5 و§6، `contracts/backup_format.md`، متجهات `free_gaps_fixed_bedtime.json` و`backup_*.json`. النماذج في `shared/models/models.dart` أضيفت لها الحقول الجديدة بقيم افتراضية (لا تكسر شيئاً). **تذكير:** طبّق إصلاح تعليق `prayer_service.dart` (`whenComplete`) إن لم يُطبَّق.
## المهام
1. [ ] **المحرك**: الأحداث المرتبطة بالصلاة في `resolveDay` ونهاية اليوم من `target_bedtime` في `dayBounds` + اختبارات `free_gaps_fixed_bedtime.json`.
2. [ ] **event_form**: «اربط بوقت الصلاة» (صلاة + إزاحة)، ويخزّن `starts_at/ends_at` المحسوبة. التذكيرات (`schedule_reminders`) تعمل تلقائياً على الكتل المحلولة؛ تأكد.
3. [ ] **الإعدادات**: قسم «النوم» (الحقول الأربعة) + مفتاح محلي «تذكير قبل موعد النوم بـ30 دقيقة» (`LocalPrefs`) يجدول إشعاراً يومياً عبر `scheduleReminder`.
4. [ ] **النسخ الاحتياطي** `features/settings/backup/`: تصدير JSON كامل من المستودعات المحلية (يعمل دون إنترنت) عبر `share_plus`، وCSV لكل جدول، واستيراد بـ `file_picker` مع **المعاينة ثم التأكيد ثم التقرير** حرفياً كـ `backup_format.md`؛ اختبارات على `backup_sample.json` تطابق `backup_import_expected.json`. (`file_picker` و`share_plus` أُضيفتا إلى `pubspec.yaml` من المدير.)
5. [ ] **AppShell → «المزيد»**: أضف «لوحة المعلومات» تفتح `/stats` (يملكها العضو 5).
## معايير القبول
`flutter analyze` و`flutter test` نظيفان؛ صدّر نسخة ثم استوردها على جهاز/جلسة أخرى فتعود البيانات (والمزامنة ترفعها).
## ممنوع
تعديل `pubspec.yaml` أو `shared/**`؛ وكتابة منطق التزام النوم (للعضو 5).
