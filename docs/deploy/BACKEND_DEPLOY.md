# نشر الخلفية (Supabase)

## 1) التشغيل المحلي
```
cd supabase
supabase start                      # يتطلب Docker
supabase db reset                   # migrations 0001–0006 ثم seed/seed.sql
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
supabase link --project-ref <PROJECT_REF>
supabase db push                    # migrations فقط، بلا seed
supabase functions deploy
```
5. تحقق: bucket `journal-audio` موجود وغير عام (Storage)، وRealtime مفعّل للجداول الـ11 (يضبطه `0001`).

## 3) المتغيرات
| أين | المتغير | ملاحظة |
|---|---|---|
| الويب `.env` | `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` | عامّان بطبيعتهما؛ الحماية بـ RLS |
| الهاتف | `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…` | نفس القيم |
| الدوال | `SUPABASE_URL`, `SUPABASE_ANON_KEY` | تُحقن تلقائياً في Edge Functions؛ لا أسرار إضافية مطلوبة |
| GitHub Secrets | `SUPABASE_ACCESS_TOKEN`, `SUPABASE_PROJECT_ID`, `SUPABASE_DB_PASSWORD` | يستعملها `deploy.yml` فقط |

الدوال لا تستخدم `service_role` أبداً: كل قراءة/كتابة بصلاحيات المستخدم عبر RLS.

## 4) النشر الآلي
- `ci.yml`: عند كل push/PR: `db reset` + اختبارات SQL + `deno check/test` + typecheck للويب + `flutter analyze`.
- `deploy.yml`: عند الدمج في `main` (وتغيّر `supabase/**`) أو يدوياً: اختبارات الدوال ← `db push --dry-run` ← `db push` ← `functions deploy`. استخدم بيئة GitHub باسم `production` مع **Required reviewers** كي لا يُنشر شيء دون موافقة.
- لا تُعدّل migration مُطبَّقة؛ أي تغيير = ملف migration جديد (0007…).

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
حذف الصف من `auth.users` يحذف بالتتالي كل صفوفه في الجداول الـ11، **لكنه لا يحذف ملفاته الصوتية** من Storage. الخطوات:
1. احذف ملفات المجلد `journal-audio/{user_id}/` عبر Storage API (أو لوحة Storage).
2. ثم: `delete from auth.users where id = '<user_id>';` (من محرّر SQL بصلاحيات المدير).
