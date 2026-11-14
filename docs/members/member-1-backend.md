# خطة العضو 1 — الخلفية (Supabase)

> اقرأ بالترتيب: `RULES.md` ← هذا الملف ← `docs/ARCHITECTURE.md` ← `docs/CONVENTIONS.md` ← `contracts/` (خصوصاً `entities.md`, `routes.md`, ما يخص دورك).

## كيف تبدأ فوراً
```
cd supabase
supabase start            # يتطلب Docker
supabase db reset         # يطبّق migrations (0001 جاهز من المدير)
supabase functions serve  # دوال Deno
```
بدون Docker: اكتب SQL ونفّذه على مشروع Supabase مجاني، واختبر الدوال بـ `deno test`.

## ما تملكه (مسارات الكتابة المسموحة)
- `supabase/**` **ما عدا** `supabase/migrations/0001_init.sql` (للمدير، لا تعدّله أبداً)
- `.github/**`, `docs/deploy/**`


## الملفات المطلوبة (الحد الأدنى)
| الملف | الوظيفة |
|---|---|
| `supabase/config.toml` | إعداد المشروع المحلي: auth (email+password)، realtime، المنطقة، حدود الدوال |
| `supabase/migrations/0002_storage.sql` | bucket خاص `journal-audio` + سياسات المالك فقط |
| `supabase/migrations/0003_rpc_search_ideas.sql` | `search_ideas(q text)` حسب `contracts/edge_functions.md` (RLS محترمة: `security invoker`) |
| `supabase/migrations/0004_user_bootstrap.sql` | trigger عند إنشاء مستخدم جديد: ينشئ صف `user_settings` افتراضي |
| `supabase/migrations/0005_constraints.sql` | قيود تحقق: `day_of_week 1..7`, `quality 1..5`, `mood/energy 1..5`, صيغة `HH:MM` للأوقات، `radius_m > 0`، `weekly_target_min >= 0`، `ends_at > starts_at` |
| `supabase/migrations/0006_views.sql` | عرض `v_week_activity_totals` (مجموع دقائق الإنجاز لكل هدف لكل أسبوع) لدعم التقارير |
| `supabase/functions/_shared/auth.ts` | استخراج المستخدم من JWT + عميل Supabase بصلاحيات المستخدم + CORS |
| `supabase/functions/prayer-times/index.ts` | حسب `contracts/edge_functions.md` (كاش + Aladhan + معالجة الأخطاء + مهلة 8 ثوانٍ) |
| `supabase/functions/weekly-report/index.ts` | حسب العقد: التجميعات + `daily[]` |
| `supabase/functions/export-data/index.ts` | تصدير كل الجداول |
| `supabase/functions/*/index.test.ts` | اختبارات Deno للدوال (محاكاة Aladhan) |
| `supabase/seed/seed.sql` | بيانات تجريبية واقعية لمستخدم تجريبي: أسبوع المستخدم (السبت كورس 17–19، الأحد جامعة، الاثنين جامعة+معهد، الأربعاء كورس، الثلاثاء/الخميس/الجمعة فراغ) + أهداف + أفكار + يوميات |
| `supabase/tests/rls_test.sql` | مستخدمان: لا قراءة/كتابة/تعديل عبر `user_id` لآخر في **كل** الجداول الـ11 |
| `supabase/tests/sync_test.sql` | تحقق: trigger يحدّث `updated_at`، الحذف الناعم، upsert بنفس `id` |
| `.github/workflows/ci.yml` | CI: `supabase db reset` + اختبارات SQL + `deno test` + (`npm run typecheck` في web) + (`flutter analyze` في mobile) |
| `.github/workflows/deploy.yml` | نشر migrations والدوال إلى مشروع الإنتاج عند الدمج في `main` (أسرار عبر GitHub Secrets) |
| `docs/deploy/BACKEND_DEPLOY.md` | خطوات إنشاء مشروع Supabase، المتغيرات، النسخ الاحتياطي، تدوير المفاتيح |
| `docs/deploy/PRIVACY.md` | سياسة بيانات التطبيق (موقع/نوم/يوميات حساسة): ما يُخزَّن، أين، كيف يُحذف، التصدير |

## المهام (بالترتيب)
1. [ ] راجع `supabase/migrations/0001_init.sql` (مولَّد) وتأكد أنه يعمل: `supabase db reset`.
2. [ ] أنجز migrations 0002–0006 (ملف لكل موضوع، قابلة لإعادة التشغيل، تعليقات عربية موجزة).
3. [ ] `_shared/auth.ts` ثم الدوال الثلاث. التزم **حرفياً** بأشكال JSON في العقد (الويب والهاتف يعتمدان عليها).
4. [ ] اختبارات RLS والمزامنة (أهم اختبار في المشروع كله).
5. [ ] `seed.sql` يطابق أسبوع المستخدم (يفيد الفريق عند التجربة).
6. [ ] CI/CD والتوثيق.

## معايير القبول
- `supabase db reset` + `seed` بلا أخطاء، واختبارات RLS تنجح (مستخدم B لا يرى صف A في أي جدول).
- استدعاء `prayer-times` مرتين لنفس (تاريخ، طريقة) → الثانية من الكاش (لا استدعاء خارجي).
- `search_ideas('كتاب')` يعيد الأفكار المطابقة في العنوان أو النص.
- `weekly-report` يطابق الشكل المحدد تماماً حتى لو كان الأسبوع فارغاً (أصفار لا `null`).

## ممنوع
- تعديل `0001_init.sql` أو أسماء الجداول/الأعمدة. إن رأيت خللاً → `CONTRACT_REQUEST.md`.
- تعطيل RLS لأي سبب. ولا استخدام `service_role` داخل الدوال لقراءة بيانات مستخدم آخر.
