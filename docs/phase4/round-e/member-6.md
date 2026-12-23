# مهمتك — العضو 6 (قاعدة البيانات: الاختبارات وفحص السحابة) · الجولة هـ

**السياق:** الهجرة `supabase/migrations/0013_phase4_field.sql` (مولَّدة، **لا تعدّلها**) أضافت أعمدة بلا جدول جديد: `user_settings.field_mode/field_state`، `goals.unit/weekly_target_pages`، `activities.pages`، `ideas.remind_before_min/group_name`. قيودها في آخر الملف (CHECK). **اقرأ أولاً:** الهجرة، وأسلوب `supabase/tests/phase4_test.sql` و`sync_test.sql` (أدوات التحقق والتنظيف)، و`supabase/tests/cloud_smoke.sql`.

## المطلوب
1. **`supabase/tests/phase4e_test.sql`** (بأسلوب الاختبارات الحالية: دالة فحص مساعدة، معاملة تنتهي بـ`rollback`، رسالة عربية لكل فحص):
   - **الافتراضات** على صف جديد: `field_mode=false`، `field_state='{}'`، `goals.unit='minutes'`، `weekly_target_pages=0`، `activities.pages` فارغ، `ideas.remind_before_min='{}'`، `group_name` فارغ.
   - **القيود:** `field_state` يُقبل كائناً (`'{}'` و`'{"skipped":{"a":"2026-12-21T10:00:00Z"}}'`) ويُرفض مصفوفة أو نصاً أو رقماً. `goals.unit` يقبل `minutes` و`pages` و`both` ويرفض غيرها. `weekly_target_pages` يقبل 0 ويرفض -1. `activities.pages` يقبل NULL و0 ويرفض -1. `remind_before_min` يقبل `{}` و`{1}` و`{43200}` وخمسة عناصر، ويرفض 6 عناصر والعنصر 0 و43201 و-5. `group_name` يقبل NULL وحرفاً واحداً و60 حرفاً، ويرفض النص الفارغ و61 حرفاً.
   - **المزامنة:** تحديث `field_state` أو `remind_before_min` يرفع `updated_at` (مشغّل التحديث القائم)، وصف قبل الهجرة (يُدرَج دون الأعمدة الجديدة) يأخذ الافتراضات.
   - **الصلاحيات:** مستخدم B لا يرى ولا يعدّل القيم الجديدة لمستخدم A (يرجع 0 صفوف)، والمالك يعدّلها.
2. **`supabase/tests/cloud_smoke.sql` (للقراءة فقط كما هو):** أضف فحص وجود الأعمدة السبعة أعلاه (فحص `information_schema.columns`) والقيود الستة المسمّاة في الهجرة. إن غاب شيء فاسرد **ما غاب** برسالة عربية تقول «الهجرة 0013 غير مطبَّقة أو ناقصة» دون أي كتابة. (هذا الفحص نفّذه المالك يدوياً بعد أن فشلت مزامنته لأن الهجرة لم تكن مطبَّقة على سحابته.)
3. **تشغيل كل الاختبارات الحالية** (`rls_test` و`sync_test` و`phase2` و`phase3` و`phase3b` و`phase4` و`constraints` و`same_owner`) على Supabase المحلي (CLI 3.x، يتطلب Docker). سجّل كل خطوة تفشل **بنصها**. أصلح ما كان عيباً في **الاختبار نفسه** (مثال سابق: حذف مباشر من `storage.objects` تمنعه حماية جديدة؛ وحُلَّ بـ`set_config('storage.allow_delete_query','true',true)`). وما كان عيباً في الهجرة أو في الدوال فاكتبه في `CONTRACT_REQUEST.md` ولا تعدّل الهجرات.

## ما يعتمد عليك وما تعتمد عليه
- العضو 7 يضيف خطوتي CI لتشغيل `supabase/tests/phase4e_test.sql` وإعادة تطبيق `0013`: **اسم ملفك ثابت كما هو أعلاه**.
- العضو 8 يشرح فحص السحابة في دليل التشخيص: اجعل رسالة النجاح كما هي (`CLOUD SMOKE: ok`).

## معايير القبول
كل فحوص ملفك الجديد تمرّ على قاعدة نظيفة، ثم تمرّ **للمرة الثانية بعد إعادة تطبيق `0013`**. اكتب في `DELIVERY_NOTES.md` **صراحةً** هل شغّلتها على Supabase المحلي الحقيقي أم على PostgreSQL عادي (وما الذي حاكيتَه)، فلا تقل «اختُبر» لما لم تشغّله. (التكامل المستمر على GitHub هو الحكم النهائي بعد الدمج.)

## ما لا تلمسه
`supabase/migrations/` و`supabase/functions/` و`supabase/seed/` و`.github/` و`docs/`.
