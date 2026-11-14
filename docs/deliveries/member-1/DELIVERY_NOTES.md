# DELIVERY_NOTES — العضو 1 (الخلفية / Supabase)

## ما أُنجز
| الملف | الحالة |
|---|---|
| `supabase/config.toml` | كامل: auth (بريد+كلمة مرور)، realtime، storage (حد 20MiB)، `verify_jwt` للدوال، مسار seed |
| `migrations/0002_storage.sql` | bucket خاص `journal-audio` + 4 سياسات للمالك فقط (أول مجلد = user_id) |
| `migrations/0003_rpc_search_ideas.sql` | `search_ideas(q)` — `security invoker`، `plainto_tsquery('simple')`، ترتيب `ts_rank` ثم `updated_at`، تتجاهل المحذوف، تُمنح لـ authenticated فقط |
| `migrations/0004_user_bootstrap.sql` | مشغّل على `auth.users` ينشئ `user_settings` افتراضياً (+ ملء للمستخدمين الموجودين) |
| `migrations/0005_constraints.sql` | كل القيود المطلوبة (+ صيغة HH:MM لأوقات `prayer_cache`) |
| `migrations/0006_views.sql` | `v_week_activity_totals` (`security_invoker`)، الأسبوع بحسب `week_start_day` ومنطقة المستخدم |
| `functions/_shared/{auth,http}.ts` | JWT + عميل بصلاحيات المستخدم + CORS + أخطاء موحّدة `{error,message}` |
| `functions/prayer-times` | كاش (<0.05°) ← Aladhan بمهلة 8ث ← حفظ upsert؛ 400/401/405/502/500؛ ترويسة `x-cache: hit|miss` |
| `functions/weekly-report` | الشكل حرفياً حسب العقد، أصفار لا null، `daily` 7 أيام، التجميع بمنطقة المستخدم الزمنية |
| `functions/export-data` | الجداول الـ11 بما فيها المحذوف ناعماً، على دفعات 1000، يحذف عمود `search` المولَّد |
| `seed/seed.sql` | مستخدم `demo@yawmi.test` / `Demo-Yawmi-2026!`، أسبوعه كما في الخطة، تواريخ نسبية لليوم، قابل لإعادة التشغيل |
| `tests/rls_test.sql` | 220 فحصاً: كل الجداول الـ11 + storage + العرض + RPC + فحوص هيكلية للسياسات |
| `tests/sync_test.sql` | 109 فحوص: trigger، حذف ناعم، upsert، منع الاختطاف، Realtime، الفهارس |
| `tests/constraints_test.sql` | 33 فحصاً للقيود (إضافي) |
| `functions/*/index.test.ts` | 36 اختبار Deno (Aladhan محاكى) |
| `.github/workflows/ci.yml`, `deploy.yml` | كما في الخطة |
| `docs/deploy/BACKEND_DEPLOY.md`, `PRIVACY.md` | كاملة |

## كيف تشغّل
`supabase start && supabase db reset` ثم أوامر الاختبار في `docs/deploy/BACKEND_DEPLOY.md` §1.

## ما تحققت منه فعلياً (وما لم أستطع)
- **جُرِّب فعلياً**: كل SQL (migrations، seed مرتين، الاختبارات الثلاثة) على PostgreSQL 16 محلي مع **shim يحاكي** `auth`/`storage`/الأدوار؛ اختبارات Deno (36 ناجحة) و`deno check` للأنواع بلا أخطاء. اختبرت أيضاً أن اختبارات RLS/المزامنة **تفشل** عند كسر سياسة أو حذف trigger عمداً.
- **لم يُجرَّب**: (1) `supabase start/db reset` الحقيقي (لا Docker هنا) — قد تختلف تفاصيل المخطط الداخلي لـ Supabase عن الـ shim. (2) طبقات `store.ts` الثلاث على PostgREST حقيقي (الاختبارات تحاكي المخزن). (3) سير عمل GitHub لم يُشغَّل (صحّتا YAML فقط). (4) الاتصال الفعلي بـ Aladhan. **يُنصح بتشغيل CI أول مرة ومراجعة أي فرق.**
- `major_version = 17` في `config.toml` يتطلب CLI حديثاً؛ اخفضه إلى 15 إن رفضه.

## قرارات (الحل الأبسط عند الغموض)
1. `activities_count` = عدد الأنشطة `done` في الأسبوع. `avg_sleep_min` = متوسط الليالي المسجّلة (الليلة تُنسب ليوم الاستيقاظ). `mood/energy` اليومية = متوسط مدوَّر لإدخالات اليوم.
2. `free_min` تقريبي كما في العقد: `7×1440 − نوم` (480 د/ليلة عند غياب التسجيل) `− اتحاد الأحداث` غير `sleep/free` وغير المتخطّاة. العميل يتجاهله ويحسب بمحركه.
3. `commute_min` من `trips` وإن لم توجد رحلات في الأسبوع فمن أحداث `commute`.
4. أهداف التقرير: النشطة، أو أي هدف له إنجاز في الأسبوع.
5. موقع seed افتراضياً الرياض (UTC+3) لأنه الأقرب لأوقات متجه الاختبار — افتراض لا أكثر.
6. `prayer-times` تجلب من جديد إن بَعُدت الإحداثيات ≥0.05° وتحدّث نفس الصف (الفريد على `(user_id,date,method)` يسمح بصف واحد فقط).
7. كل دالة مقسّمة `handler.ts` (منطق نقي) / `store.ts` (Supabase) / `index.ts` (ربط) لسهولة الاختبار.

## ملاحظات للمدير/الفرق الأخرى
- **الإدراج لا يعدّل `updated_at`**: المشغّل على UPDATE فقط، فصف جديد يحتفظ بقيمة العميل (يختبره `sync_test`). التحديث يتجاهل قيمة العميل دائماً. محرك المزامنة (M4) يجب أن يعتمد على النسخة المُرجَعة بعد الدفع.
- **`search_ideas` بتجذيع `simple`**: مطابقة كلمة كاملة؛ «كتاب» لا تطابق «الكتاب». هذا ما يحدده العقد.
- **`v_week_activity_totals`** تشمل صفوفاً `goal_id = null` (أنشطة بلا هدف) — صفّها عند العرض إن لزم.
- **upsert لـ `user_settings`**: فريد على `user_id` والصف يُنشأ عند التسجيل؛ على العملاء الـ upsert بـ `id` الصف الموجود لا بـ id جديد.
- **حذف الحساب** يدوي (حذف الصوت من Storage ثم `auth.users`)؛ أوصي بدالة `delete-account` لاحقاً (تحتاج قراراً بخصوص `service_role` الذي تمنعه القواعد حالياً).
- لا `CONTRACT_REQUEST.md` ولا `DEPS_REQUEST.md` (لم أحتج تغيير عقود أو اعتماديات).
