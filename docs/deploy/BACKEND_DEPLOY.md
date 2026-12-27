# نشر الخلفية (Supabase)

> **للانتقال إلى Supabase سحابي لأول مرة (ويندوز، خطوة بخطوة): `docs/deploy/SUPABASE_CLOUD_QUICKSTART.md`.** وللتحقق بعد التطبيق: `supabase/tests/cloud_smoke.sql` (قراءة فقط).

## 1) التشغيل المحلي
```
cd supabase
supabase start                      # يتطلب Docker
supabase db reset                   # migrations 0001–0014 بالترتيب (انظر §2ب) ثم seed/seed.sql
supabase functions serve            # دوال Deno (تحتاج JWT مستخدم)
```
- حساب تجريبي محلي (من `seed.sql`): `demo@yawmi.test` / `Demo-Yawmi-2026!` — للتطوير فقط.
- الاختبارات (بعد `db reset`):
```
export DB_URL=postgresql://postgres:postgres@127.0.0.1:54322/postgres
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/sync_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/constraints_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase2_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase3_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase3b_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/same_owner_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4e_test.sql
psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4g_test.sql
deno test supabase/functions/
```
- بدون Docker: أنشئ مشروعاً مجانياً ونفّذ ملفات `migrations/` بالترتيب من محرّر SQL، واختبر الدوال بـ `deno test`.

## 2) إنشاء مشروع الإنتاج
1. أنشئ مشروعاً جديداً على supabase.com. **اختر المنطقة الأقرب لمعظم المستخدمين** (لا تُغيَّر لاحقاً) وسجّل كلمة مرور قاعدة البيانات في مدير كلمات مرور.
2. من Project Settings → API دوّن: `Project URL`، ومفتاح العميل العام (anon / publishable). **لا تضع أي مفتاح سري (service_role / secret) في تطبيق الويب أو الهاتف أو المستودع.**
3. Authentication → URL Configuration: اضبط `Site URL` على عنوان الويب الفعلي وأضف عناوين إعادة التوجيه. فعّل **Confirm email** في الإنتاج.
4. الربط والنشر اليدوي الأول:
```
supabase login
supabase link --project-ref wgqxjfkgjvarczhzotlt   # معرّف مشروعك، دون < و>
supabase db push --remote           # migrations فقط، بلا seed. (CLI 3.x: بلا --remote يستهدف القاعدة المحلية!)
supabase functions deploy --use-api # بلا Docker؛ التفاصيل في EDGE_FUNCTIONS_DEPLOY.md
```
5. تحقق: bucket `journal-audio` موجود وغير عام (Storage)، وRealtime مفعّل للجداول الـ13 (يضبطه `0001`، ولجدولي القرآن `0014`).

## 2ب) ترتيب تطبيق الهجرات
**الترتيب الإلزامي: `0001` ثم `0007` ثم `0008` ثم `0009` ثم `0010` ثم `0011` ثم `0012` ثم `0013` ثم `0014`** (وبين `0001` و`0007` الهجرات `0002`–`0006` للخلفية). الأرقام الأربعة خانات فيُطبَّق الترتيب تلقائياً بـ `supabase db reset` و`supabase db push`؛ التطبيق اليدوي من محرّر SQL يجب أن يحترمه حرفياً دون تخطّي ملف.

| # | الملف | مصدره | ما يضيفه | يعتمد على |
|---|---|---|---|---|
| 1 | `0001_init.sql` | المدير (مولَّد) | الجداول الـ11 والأنواع (منها `prayer_name`) وRLS ومشغّل `updated_at` وRealtime | — (لقاعدة فارغة فقط) |
| 2–6 | `0002`…`0006` | العضو 1 | bucket الصوت، `search_ideas`، إنشاء `user_settings` تلقائياً، قيود التحقق، العرض `v_week_activity_totals` | 0001 |
| 7 | `0007_phase2_columns.sql` | المدير (مولَّد) | النوم المستهدف وسماحياته، ربط الأحداث والتذكيرات بالصلاة (`anchor_prayer`، `remind_*`) | 0001 (نوع `prayer_name`) |
| 8 | `0008_phase3_routines.sql` | المدير (مولَّد) | روتين متعدد الأيام (`days_mask`، `day_overrides`)، مسارات `from/to_place_id`، `margin_min`، `learn`، الأوقات الفعلية `actual_*`، مراسي النوم، `trip_margin_min` | 0001 (`places`، `prayer_name`) |
| 9 | `0009_phase3_anchors.sql` | المدير (مولَّد) | رحلات مرتبطة بروتين: `anchor_routine_id` و`anchor_side` + القيد `routines_p3b_check` | 0001 (`routines`) |
| 10 | `0010_same_owner.sql` | المدير (مولَّد) | الدالة `enforce_same_owner` و4 مشغّلات (`routines`/`events`/`trips`/`activities`) تمنع أن يشير صف إلى صف يملكه مستخدم آخر (خطأ 23503) | 0001، و0008/0009 (أعمدة `from/to_place_id` و`anchor_routine_id` التي تراقبها) |
| 11 | `0011_phase4_prayer.sql` | المدير (مولَّد) | `user_settings.prayer_settings` (jsonb، كائن أو `NULL`) و`places.prayer_venue` (علامة المسجد: `mosque_home` أو `mosque_campus` أو `mosque_travel` أو `NULL`) + القيدان `user_settings_prayer_check` و`places_prayer_venue_check` | 0001 (`user_settings`، `places`) |
| 12 | `0012_api_grants.sql` | المدير (مولَّد) | `grant usage on schema public` + `select, insert, update, delete` على الجداول الـ11 للدور `authenticated` فقط (و`anon` لا شيء). مشاريع Supabase الجديدة لا تمنحها تلقائياً | 0001 |
| 13 | `0013_phase4_field.sql` | المدير (مولَّد) | أعمدة الوضع الميداني وأهداف الصفحات وتذكيرات المهام (7 أعمدة) وقيودها | 0001 |
| 14 | `0014_quran.sql` | المدير (مولَّد) | `user_settings.quran` وجدولا `quran_segments` و`quran_tests` مع RLS والقيود و`updated_at` وRealtime وصلاحيات `authenticated` ومشغّل المالك نفسه | 0001، و0010 (الدالة `enforce_same_owner`) |
| 15 | `0015_habits.sql` | المدير (مولَّد) | جدولا `habits` و`habit_logs` بكل ما للجداول القائمة. تسبق أي APK أو نشر ويب من الجولة L، ثم يُعاد نشر `export-data` | 0001، و0010 |
| 16 | `0016_steps.sql` | المدير (مولَّد) | جدولا `step_lists` و`step_logs`. تسبق أي APK أو نشر ويب من الجولة M، ثم يُعاد نشر `export-data` | 0001، و0010 |

- **الإنتاج القائم**: `supabase db push` يطبّق ما لم يُطبَّق فقط (راجع `supabase migration list` أولاً)؛ قاعدة عند `0013` تتلقى `0014` وحده. (CLI 3.x: `supabase migration list --remote`؛ بلا `--remote` يعرض القاعدة المحلية.) خذ نسخة احتياطية قبل الدفع (§5).
- **`0014` تسبق أي APK أو نشر ويب** فيه واجهة الحفظ، ثم `cloud_smoke.sql`، ثم إعادة نشر `export-data`. خطوات SQL Editor: `SUPABASE_CLOUD_QUICKSTART.md` §11.
- `0007`–`0014` إضافية بالكامل (أعمدة بقيم افتراضية أو null) وقابلة لإعادة التشغيل؛ الصفوف القديمة تبقى صالحة.
- **`anchor_routine_id` رابط ناعم بلا مفتاح أجنبي** (حسب العقد §3b): حذف الروتين الرئيسي لا يحذف رحلتيه ولا يفرّغ ارتباطهما، والمحرك يخفي اليتيم. التطبيق هو من يحذف الرحلتين مع الروتين. ومنذ `0010` يُرفض فقط أن يشير إلى روتين **موجود** يملكه مستخدم آخر (23503)؛ المعرّف غير الموجود يبقى مقبولاً.
- **`0010` على الإنتاج القائم**: المشغّلات تفحص الصفوف الجديدة والمعدَّلة فقط ولا تتحقق من الصفوف القديمة. قبل الدفع تأكّد أنه لا مراجع قديمة عبر المستخدمين (يجب أن يعيد 0):
```
select count(*) from routines r join places p on p.id in (r.place_id, r.from_place_id, r.to_place_id) where p.user_id <> r.user_id;
```
  (وانظر `same_owner_test.sql` للأعمدة الاثني عشر كاملة).
- `0001` و`0007`–`0014` **مولَّدة من `build/spec.py` بيد المدير**: لا تُعدَّل يدوياً أبداً، وCI يفشل إن اختلف ملف مولَّد عن المحفوظ (§4). أي تغيير جديد = ملف هجرة جديد بالرقم التالي من المدير.
- **المرحلة 4 (`0011`)**: لا جدول جديد. `prayer_settings` **فارغة (`NULL`) افتراضياً** وتعني أن كتل الصلاة المولَّدة معطَّلة؛ تصبح كائن JSON فقط عندما يحفظ المستخدم إعداداته (مصفوفة أو نص أو رقم يُرفض). **علامة المسجد على المكان** (`places.prayer_venue`) وليست في `places.kind` (يبقى 5 قيم). **سجل القياس (مدة المشي والصلاة) محلي في الهاتف فقط**: لا جدول ولا عمود له على الخادم، ولا يُزامَن ولا يُصدَّر عبر `export-data`.
- **تحقق بعد التطبيق** (يجب أن يعيد 6، ثم 5 للمشغّلات):
```
select count(*) from pg_constraint where conname in (
  'user_settings_p2_check','events_anchor_check','ideas_remind_check',
  'user_settings_p3_check','routines_p3_check','routines_p3b_check');
select count(*) from pg_trigger where tgname like '%\_same\_owner' and not tgisinternal;   -- 5 (4 من 0010 وواحد من 0014)
-- بعد 0011 (يجب أن يعيد 2):
select count(*) from pg_constraint where conname in ('user_settings_prayer_check','places_prayer_venue_check');
```
- **صلاحيات الجداول (GRANT) على Supabase السحابي — مهم:** المشاريع الجديدة (منذ 30 مايو 2026، وتشمل المشاريع القائمة للجداول الجديدة منذ 30 أكتوبر 2026) **لا تمنح تلقائياً** جداول `public` للأدوار `anon`/`authenticated`، والهجرات `0001…0011` لا تمنح الجداول (تمنح فقط `search_ideas` والعرض الأسبوعي)؛ **تحلّ ذلك الهجرة `0012_api_grants.sql`** فلا تُهمَل عند التطبيق اليدوي. بدون منحٍ صريح يفشل كل طلب من التطبيق بالخطأ `42501 permission denied` رغم سلامة RLS. المحلي (`supabase start`) والاختبارات قد تعمل لأن الأداة تمنح افتراضياً (حسب إصدارها)، فلا يظهر الفرق إلا على السحابة. `0012` تمنح `select, insert, update, delete` على الجداول الـ11 للدور `authenticated` فقط، و`0014` تمنح جدولي القرآن (الخطوة 5 في `SUPABASE_CLOUD_QUICKSTART.md`). `cloud_smoke.sql` يكشف غيابها، وCI يجرّبها على قاعدة سُحبت منها الصلاحيات.
- لا تُشغَّل `seed.sql` على الإنتاج إطلاقاً (للتطوير المحلي فقط).

## 3) المتغيرات
| أين | المتغير | ملاحظة |
|---|---|---|
| الويب `.env` | `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` | عامّان بطبيعتهما؛ الحماية بـ RLS |
| الهاتف | `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…` | نفس القيم |
| الدوال | `SUPABASE_URL`, `SUPABASE_ANON_KEY` | تُحقن تلقائياً في Edge Functions؛ لا أسرار إضافية مطلوبة. (`SUPABASE_ANON_KEY` موسوم عند Supabase بأنه مفتاح *legacy*؛ والمعتمد الجديد `SUPABASE_PUBLISHABLE_KEYS` قاموس JSON. إن عُطّلت المفاتيح القديمة وغاب `SUPABASE_ANON_KEY` تعيد `export-data` الخطأ 500 `server_misconfigured` — انظر `CONTRACT_REQUEST.md`.) |
| الويب/الهاتف | قيمة `SUPABASE_ANON_KEY` | تقبل المفتاح الجديد `sb_publishable_…` أو القديم `anon` (JWT) |
| GitHub Secrets | `SUPABASE_ACCESS_TOKEN`, `SUPABASE_PROJECT_ID`, `SUPABASE_DB_PASSWORD` | يستعملها `deploy.yml` فقط |

الدوال لا تستخدم `service_role` أبداً: كل قراءة/كتابة بصلاحيات المستخدم عبر RLS.

## 4) النشر الآلي
- `ci.yml`: عند كل push/PR: `db reset` + اختبارات SQL + `deno check/test` + typecheck للويب + `flutter analyze`.
- **job `generated` في `ci.yml`**: يشغّل `python build/generate_contracts.py` و`python tools/phase3_reference.py` ثم `git diff --exit-code --ignore-cr-at-eol` على `contracts/ supabase/migrations web/src/shared mobile/lib/shared` (ويفشل أيضاً إن وُلد ملف جديد غير مرفوع)، فيفشل البناء إن اختلف ملف مولَّد عن المحفوظ. الإصلاح: التعديل في `build/spec.py` (المدير) ثم إعادة التوليد، لا تحرير الملف المولَّد يدوياً.
- `deploy.yml`: عند الدمج في `main` (وتغيّر `supabase/**`) أو يدوياً: فحص الأسرار (`check-secrets`: إن غاب أيٌّ منها **يُتخطّى النشر بهدوء** مع إشعار يسمّي الناقص، ولا يحمرّ الرفع) ← اختبارات الدوال ← `db push --remote --dry-run` ← `db push --remote --yes` ← `functions deploy --use-api`. ضع الأسرار الثلاثة في **Repository secrets** (لا Environment secrets). استخدم بيئة GitHub باسم `production` مع **Required reviewers** كي لا يُنشر شيء دون موافقة.
- لا تُعدّل migration مُطبَّقة؛ أي تغيير = ملف migration جديد بالرقم التالي (من المدير؛ انظر §2ب).

## 5) النسخ الاحتياطي والاستعادة
- حسب خطة Supabase قد تتوفر نسخ يومية أو PITR؛ **تحقق من خطتك** ولا تفترض وجودها (الخطة المجانية لا تضمنها).
- نسخة يدوية دورية (أسبوعياً على الأقل، وقبل أي migration كبيرة):
```
supabase db dump --linked -f backup-$(date +%F)-schema.sql
supabase db dump --linked --data-only -f backup-$(date +%F)-data.sql
```
  خزّنها مشفّرة خارج المستودع (تحوي يوميات وبيانات موقع ونوم).
- ملفات الصوت في Storage لا تدخل `db dump`؛ انسخها عبر Storage API/CLI عند الحاجة.
- جرّب الاستعادة مرة على مشروع تجريبي: `psql "$TEST_DB_URL" -f backup-…-schema.sql` ثم `-data.sql`.
- للمستخدم أن يصدّر بياناته بنفسه عبر الدالة `export-data`.

## 6) تدوير المفاتيح
1. **عند الاشتباه بتسرّب** مفتاح سري أو رمز وصول: ألغِه فوراً من لوحة Supabase (Project Settings → API / Account → Access Tokens) وأنشئ بديلاً.
2. حدّث GitHub Secrets، ثم أعد تشغيل `deploy.yml` يدوياً للتأكد.
3. إن دُوِّر مفتاح العميل العام أو سرّ JWT: حدّث `.env` للويب وأصدر نسخة جديدة من تطبيق الهاتف؛ ستنتهي جلسات المستخدمين الحالية ويعيدون الدخول.
4. دوِّر كلمة مرور قاعدة البيانات (Project Settings → Database) وحدّث `SUPABASE_DB_PASSWORD`.
5. سياسة مقترحة: مراجعة كل الأسرار كل 90 يوماً، وفوراً عند مغادرة أي شخص يملك وصولاً.

## 7) حذف حساب مستخدم (يدوي حالياً)
حذف الصف من `auth.users` يحذف بالتتالي كل صفوفه في الجداول الـ13، **لكنه لا يحذف ملفاته الصوتية** من Storage. الخطوات:
1. احذف ملفات المجلد `journal-audio/{user_id}/` عبر Storage API (أو لوحة Storage).
2. ثم: `delete from auth.users where id = '<user_id>';` (من محرّر SQL بصلاحيات المدير).
