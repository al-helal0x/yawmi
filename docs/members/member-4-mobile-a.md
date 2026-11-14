# خطة العضو 4 — الهاتف أ — النواة والمزامنة والجدول

> اقرأ بالترتيب: `RULES.md` ← هذا الملف ← `docs/ARCHITECTURE.md` ← `docs/CONVENTIONS.md` ← `contracts/` (خصوصاً `entities.md`, `routes.md`, ما يخص دورك).

## كيف تبدأ فوراً
```
cd mobile
flutter create --org com.yawmi --project-name yawmi --platforms android,ios .   # مرة واحدة محلياً (لا تُسلّم android/ ios/)
flutter pub get
flutter run          # Demo mode (بدون dart-define)
flutter analyze && flutter test
```
راجع `mobile/PLATFORM_SETUP.md`.

## ما تملكه (مسارات الكتابة المسموحة)
- `mobile/lib/core/**`
- `mobile/lib/app/app_shell.dart` (بقية `app/` للمدير)
- `mobile/lib/features/auth/**`, `schedule/**`, `prayer/**`, `settings/**`
- `mobile/test/core/**`, `mobile/test/schedule/**`


## الملفات المطلوبة
| الملف | الوظيفة |
|---|---|
| **core/db/repo_bootstrap.dart** | `Future<void> bootstrapRepos()`: يفتح SQLite ويسجّل `SqliteRepo<T>` لكل كيان عبر `RepoRegistry.register<T>`؛ في Demo (`kIsDemo`) يبقي `InMemoryRepo` (الـ stub الحالي) |
| core/db/local_database.dart | فتح قاعدة SQLite (sqflite)، المخطط المحلي، الترحيل |
| core/db/sqlite_repo.dart | `class SqliteRepo<T extends Entity> implements Repo<T>` — `upsert` يضع `dirty=1`، `watch()` ينبعث بعد كل تغيير، يحترم `deletedAt` |
| **core/sync/sync_engine.dart** | `void startSyncEngine()` + `syncNow()` + `syncStatusProvider` (idle/syncing/offline/error) حسب `contracts/sync_protocol.md` (دفع ثم سحب، Realtime، كل 15 دقيقة، عند عودة الاتصال). لا شيء يعمل في Demo |
| core/sync/sync_tests | اختبارات: تعارض (المحلي الأحدث يفوز/الخادم الأحدث يفوز)، حذف ناعم، عدم فقدان صف dirty، ترتيب الجداول (المفاتيح الأجنبية) — بخادم وهمي |
| **core/notifications/notification_service.dart** | `initNotifications()`, `scheduleReminder({id,title,body,at})`, `cancelReminder(id)` (flutter_local_notifications + timezone) + تذكيرات الصلاة والاستعداد قبل المواعيد |
| core/prayer/prayer_service.dart | جلب الأوقات: Edge Function `prayer-times` (وفي Demo: Aladhan مباشرة) + كاش محلي لـ 7 أيام مقدماً |
| **app/app_shell.dart** | `AppShell({required Widget child})`: شريط سفلي (اليوم · الأفكار · الأهداف · اليوميات · المزيد)، زر عائم يستدعي `showQuickCaptureSheet(context)` من `features/ideas/quick_capture_sheet.dart`، أيقونة حالة المزامنة، صفحة «المزيد» |
| features/auth/auth_routes.dart, auth_page.dart, auth_controller.dart | `/login` (Supabase Auth بريد/كلمة مرور) |
| **features/auth/auth_redirect.dart** | `String? authRedirect(BuildContext, GoRouterState)`: `/login` إن لم توجد جلسة (ويمرّر دائماً في Demo)، و`/onboarding` إن لم توجد `user_settings` مكتملة |
| features/settings/* | `/settings` و`/onboarding` (نفس حقول نسخة الويب) + تصدير + خروج + تشغيل/إيقاف تتبع الرحلات (اقرأ/اكتب مفتاحاً في shared_preferences باسم `tracking_enabled`) |
| features/prayer/prayer_strip.dart | شريط الصلاة + الصلاة القادمة |
| features/schedule/engine/resolve_routines.dart | `List<ResolvedBlock> resolveDay(DateTime date, List<Routine>, List<CalEvent>, PrayerDay, UserSettings)` |
| features/schedule/engine/compute_gaps.dart | `List<Gap> computeGaps(List<ResolvedBlock>, DateTime dayStart, DateTime dayEnd, int safetyMarginPct, {int minGapMin = 15})` |
| test/schedule/engine_test.dart | يقرأ `contracts/test_vectors/free_gaps.json` + حالات الحواف (نفس حالات الويب) |
| features/schedule/today_page.dart | الخط الزمني + شريط الصلاة + بطاقات الفراغ مع `suggestForGap` (من `features/goals/suggest_for_gap.dart`) وزر «ابدأ» ينشئ `Activity` |
| features/schedule/week_page.dart, routines_page.dart, routine_form.dart | كما في نسخة الويب |
| features/schedule/schedule_routes.dart | `scheduleRoutes`: `/today`, `/week`, `/routines` |
| */*_providers.dart, *_strings.dart | Riverpod + النصوص العربية |

## المهام (بالترتيب)
1. [ ] المحرك + اختباراته (يجب أن يطابق نتائج الويب حرفياً عبر `free_gaps.json`).
2. [ ] `AppShell` + `auth_redirect` + شاشات Demo للجدول (هكذا يرى الجميع شيئاً يعمل).
3. [ ] `SqliteRepo` + `local_database`.
4. [ ] `sync_engine` (أصعب جزء: اختبره جيداً).
5. [ ] الإشعارات والصلاة.
6. [ ] الإعدادات والـ onboarding وتصدير البيانات.
7. [ ] صقل: حالات فارغة، دون إنترنت، وضع داكن، أداء القوائم.

## معايير القبول
- Demo: روتين الأحد في `free_gaps.json` يعطي `expected_blocks` و`expected_gaps`.
- مع Supabase: صف يُنشأ بدون إنترنت يُدفع عند العودة؛ تعديل من الويب يصل خلال 15 ثانية والتطبيق مفتوح.
- `flutter analyze` نظيف، اختبارات المحرك والمزامنة تنجح.

## ممنوع
- تعديل `pubspec.yaml`، `router.dart`، `bootstrap.dart`، `shared/**`، أو مجلدات `android/ ios/`.
- كتابة منطق الاقتراح (يملكه العضو 5): استدعِ `suggestForGap` فقط (الـ stub يعيد قائمة فارغة).
