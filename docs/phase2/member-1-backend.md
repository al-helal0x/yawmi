# المرحلة 2 — العضو 1 (الخلفية)
ابدأ من الشجرة المحدَّثة التي استلمتها. اقرأ: `contracts/backup_format.md` و`contracts/entities.md` (الحقول الجديدة) و`supabase/migrations/0007_phase2_columns.sql` (من المدير، **لا تعدّله**).

## المهام
1. [ ] تحقق أن `0007` يعمل على قاعدة جديدة (`db reset`) وعلى قاعدة فيها بيانات (إضافي فقط، آمن لإعادة التشغيل).
2. [ ] `supabase/tests/phase2_test.sql`: القيم الافتراضية (`bedtime_tolerance_min = 30`)، رفض `target_bedtime = '25:99'` و`bedtime_tolerance_min = 2` و`anchor_offset_min = 5000`، قبول القيم الصحيحة، RLS على الأعمدة الجديدة (مستخدم آخر لا يقرأ/يعدّل)، وأن `0007` لا يكسر `rls_test.sql` الحالي.
3. [ ] `functions/export-data`: أضف `"format": "yawmi-backup"` و`"version": 2` في الرد (بقية الشكل كما هو) + حدّث اختبار Deno.
4. [ ] `seed/seed.sql`: للمستخدم التجريبي `target_bedtime = '23:00'` و`target_wake_time = '05:30'`؛ حدث واحد مرتبط بالمغرب (`anchor_prayer = 'maghrib'`, offset −30)؛ فكرة من نوع `task` بتذكير مرتبط بالفجر (`remind_prayer = 'fajr'`, `remind_date` غداً)؛ وسجلات نوم تغطي ليالي محققة وفائتة.
5. [ ] `.github/workflows/ci.yml`: أضف `phase2_test.sql`.
6. [ ] `docs/deploy/PRIVACY.md`: فقرة عن النسخ الاحتياطي (الملف يحوي كل بياناتك الشخصية: موقع، نوم، يوميات، فيجب حفظه بأمان).
## معايير القبول
`supabase db reset` + كل اختبارات SQL (القديمة والجديدة) تنجح، و`deno test` ينجح، و`export-data` يعيد `format/version`.
## ممنوع
تعديل `0001_init.sql` أو `0007`، أو تغيير شكل ردود الدوال الأخرى.
