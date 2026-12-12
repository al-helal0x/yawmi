# مهمتك — العضو 1 (الخلفية) · الجولة ب: المحركات

## الهدف
تأمين طبقة البيانات لميزة الصلاة: اختبارات الهجرة `0011`، وبيانات التجربة، والتصدير، ودليل النشر. **لا تغيّر الهجرة نفسها** (للمدير). إن رأيت فيها مشكلة فاكتبها في `CONTRACT_REQUEST.md`.

## ما في الهجرة `supabase/migrations/0011_phase4_prayer.sql` (اقرأها أولاً)
- `user_settings.prayer_settings jsonb` **قابل لـ`NULL`**؛ القيد يقبل `NULL` أو كائن JSON (`jsonb_typeof = 'object'`). **`NULL` تعني أن كتل الصلاة المولَّدة مُعطَّلة.**
- `places.prayer_venue text` قابل لـ`NULL`؛ القيم: `mosque_home` أو `mosque_campus` أو `mosque_travel`.
- **لا يوجد** جدول جديد ولا عمود `prayer_observations`: سجل القياس محلي في الهاتف فقط ولا يُزامَن ولا يُصدَّر من الخادم. إن وجدت أي إشارة لـ`prayer_observations` فلا تنفّذها.

## المطلوب
1. **`supabase/tests/phase4_test.sql`** على نمط `phase3b_test.sql` (معاملة تُلغى، `check` و`rejects`). يغطي:
   - `prayer_settings` تقبل `NULL`، وتقبل كائناً، وتُرفض عند مصفوفة أو نص أو رقم.
   - `prayer_venue` تقبل `NULL` والقيم الثلاث، وتُرفض عند أي قيمة أخرى (بما فيها `home` و`mosque`).
   - الأعمدة الجديدة لا تكسر الصفوف القديمة (إدراج صف `user_settings` ومكان دون ذكرها يعمل ويعطي `NULL`).
   - RLS: مستخدم آخر لا يرى ولا يعدّل `prayer_settings` ولا `prayer_venue` لغيره.
   - المزامنة: تعديل `prayer_settings` و`prayer_venue` يحرّك `updated_at` ويظهر في السحب التزايدي كما في `sync_test.sql`.
2. **`supabase/seed/seed.sql`:** أضف للمستخدم التجريبي مكانين بعلامة مسجد (`mosque_home` و`mosque_campus`). **اترك `prayer_settings` فارغة (`NULL`)** حتى تبقى كل المتجهات والعروض القديمة صحيحة. يجب أن يبقى الـseed قابلاً لإعادة التشغيل.
3. **`supabase/functions/export-data`:** تأكد أن `user_settings.prayer_settings` و`places.prayer_venue` تُصدَّر كما هي (قيمة كائن أو `NULL`) بلا تعديل. أضف اختباراً في `index.test.ts` على نمط اختبار المرحلة 3.
4. **`.github/workflows/ci.yml`:** في وظيفة `database` فقط أضف خطوتين: «Migration 0011 is re-runnable» و«Phase 4 tests» (تشغيل `phase4_test.sql`) بعد خطوات المرحلة 3. **لا تضف وظائف ويب أو هاتف أو بناء APK** (المدير يضيفها لاحقاً).
5. **`docs/deploy/BACKEND_DEPLOY.md`:** حدّث قائمة تطبيق الهجرات لتشمل `0011`، مع سطر عن أن `prayer_settings` فارغة افتراضياً وأن علامة المسجد على المكان.

## الحَكَم
لا متجه لك هنا؛ الحَكَم هو الهجرة نفسها و`contracts/phase4_prayer.md` القسم 1. وخضرة الاختبارات التي تكتبها على قاعدة حقيقية (`supabase start` ثم `supabase db reset`).

## معايير القبول
- `phase4_test.sql` يمر على قاعدة محلية، وكل اختباراتك القديمة ما زالت تمر.
- اختبارات `export-data` تمر (`deno test` كما في اختباراتك السابقة).
- اذكر في ملاحظاتك صراحةً: هل شغّلتَ `supabase start` و`db reset` فعلاً أم لا (لم يُجرَّب أي شيء على قاعدة حقيقية حتى الآن، وهذا أهم ما نحتاج معرفته).

## ما لا تلمسه
أي ملف خارج `supabase/` و`.github/` و`docs/deploy/`. ولا تعدّل الهجرات.
