# تقرير الدمج — 14 نوفمبر 2026 (دمج جزئي: الأعضاء 1–4)

## الحالة
| العضو | الدور | الدمج | ملاحظات |
|---|---|---|---|
| 1 | الخلفية | ✅ 30 ملفاً | لم يُشغَّل على Supabase حقيقي (انظر أدناه) |
| 2 | الويب أ | ✅ 51 ملفاً | |
| 3 | الويب ب | ✅ 51 ملفاً | |
| 4 | الهاتف أ | ✅ 49 ملفاً | لم يُشغَّل `flutter analyze` |
| 5 | الهاتف ب | ⛔ **لم يُستلم** | stubs المدير باقية مكانه |

## إصلاحات المدير
1. `tools/merge.py`: `lstrip("./")` كان يحذف النقطة من `.github` فيرفض workflows العضو 1 خطأً. صُحّح.
2. `web/.../QuickCapture.tsx`: رفع الزر العائم فوق الشريط السفلي على الجوال (`bottom-20 md:bottom-6`).
3. `mobile/lib/app/app.dart`: تطبيق `themeMode` من `user_settings.theme` (CONTRACT_REQUEST للعضو 4).

## بعد المراجعة (تنفيذ ملاحظات المراجع)
- حُذف `web/tsconfig.tsbuildinfo` وأُضيف `.gitignore`.
- الحالة مثبّتة في Git: الوسم `merged-1-4` (المجلد `.git` داخل الحزمة).
- حزمة العضو 5 مبنية من هذه الحالة مع `START_HERE.md` محدَّث (انظر `yawmi-member-5-mobile-b.zip`).

## تحقق مُنفَّذ فعلاً (الويب)
- `npm run typecheck` نظيف · `npm test` 112/112 (بما فيها `free_gaps.json`) · `npm run build` ينجح (PWA).

## لم يُتحقق منه (بيئة بلا Flutter/Deno/Postgres/Docker)
- الخلفية: `supabase db reset`، اختبارات RLS/sync/constraints، دوال Deno، CI.
- الهاتف: `flutter analyze/test`، المزامنة على جهاز، الإشعارات.
- التكامل الحي (ويب ↔ هاتف ↔ Supabase).

## فحوص تقاطع أُجريت ساكناً — سليمة
- كل مسارات `routes.md` للويب مربوطة؛ `suggestForGap` (M3) مستدعاة من `TodayPage` (M2).
- `prayer-times` (M1) تعيد صف `prayer_cache` كما يتوقعه الويب والهاتف.
- `user_settings`: الويب والهاتف يعيدان استخدام `id` الصف الموجود (يتوافق مع مشغّل M1).
- الجداول الـ11 ضمن `supabase_realtime` في 0001.

## المتبقي (بالترتيب)
1. استلام `yawmi-member-5-delivery.zip` ثم `merge.py` له.
2. على جهاز فيه Docker: `supabase start && supabase db reset` + اختبارات SQL + `deno test`.
3. على جهاز فيه Flutter: `flutter create ...` ثم `analyze/test` ثم أذونات `PLATFORM_SETUP.md`.
4. تطابق `suggestForGap` بين `suggest.ts` و`suggest_for_gap.dart` (قرارات M3 الحدّية في DELIVERY_NOTES الخاص به: التعادل بأقدم نشاط، التقريب `round(x/5)*5`).
5. نقاط تفاوت M2/M4 المتفقة أصلاً: `after_previous`، حدث `skipped`، نافذة اليوم الاحتياطية — راجع `free_gaps.json` على الجهتين.
6. `major_version = 17` في `supabase/config.toml` — اخفضه إلى 15 إن رفضه الـ CLI.
