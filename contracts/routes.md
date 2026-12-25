# المسارات (ويب وهاتف متطابقة)

| المسار | الصفحة | مالك الويب | مالك الهاتف |
|---|---|---|---|
| `/login` | تسجيل الدخول (عام) | M2 | M4 |
| `/today` | اليوم: الخط الزمني + الفراغات + شريط الصلاة | M2 | M4 |
| `/week` | الأسبوع | M2 | M4 |
| `/routines` | إدارة الروتين الأسبوعي | M2 | M4 |
| `/settings` | الإعدادات (+ هدف النوم + النسخ الاحتياطي: تصدير/استيراد) | M2 | M4 |
| `/onboarding` | الإعداد الأولي (الموقع، طريقة الحساب، المنطقة الزمنية) | M2 | M4 |
| `/ideas` | صندوق الأفكار | M3 | M5 |
| `/ideas/:id` | تفاصيل فكرة | M3 | M5 |
| `/goals` | الأهداف + سجل الإنجاز | M3 | M5 |
| `/journal` | اليوميات | M3 | M5 |
| `/reports` | **لوحة المعلومات** (الرسوم الذكية، ويب) | M3 | — |
| `/stats` | **لوحة المعلومات** (هاتف: نسخة مختصرة) | — | M5 |
| `/places` | الأماكن (+ الرحلات في الويب كتبويب) | M3 | M5 |
| `/trips` | الرحلات (هاتف فقط) | — | M5 |
| `/sleep` | النوم | M3 | M5 |

## التنقل
> **من الجولة ح يحكم `navigation_ui.md`** ويحلّ محل السطرين التاليين.
- **الويب**: شريط جانبي: اليوم، الأسبوع، الأفكار، الأهداف، اليوميات، التقارير، الأماكن، النوم، الإعدادات. (`AppShell` — M2)
- **الهاتف**: شريط سفلي: اليوم · الأفكار · الأهداف · اليوميات · المزيد (الأسبوع، الروتين، الأماكن، الرحلات، النوم، الإعدادات). زر عائم دائم للإضافة السريعة. (`AppShell` — M4)

## نقاط الالتقاء بين الأعضاء (Seams) — أسماء ثابتة
| ما | يستدعيه | ينفّذه | التوقيع |
|---|---|---|---|
| الإضافة السريعة (ويب) | `AppShell` (M2) يركّب `<QuickCaptureHost/>` | M3 `features/ideas/QuickCapture.tsx` | `export function QuickCaptureHost(): JSX.Element` — يتولى الزر العائم + اختصار Ctrl/Cmd+K |
| الإضافة السريعة (هاتف) | `AppShell` (M4) زر عائم | M5 `features/ideas/quick_capture_sheet.dart` | `Future<void> showQuickCaptureSheet(BuildContext context)` |
| اقتراح نشاط للفراغ (ويب) | `TodayPage` (M2) | M3 `features/goals/suggest.ts` | `suggestForGap(i: { gapMin:number; goals:Goal[]; activities:Activity[]; weekStartISO:string }): Suggestion[]` |
| اقتراح نشاط للفراغ (هاتف) | `TodayPage` (M4) | M5 `features/goals/suggest_for_gap.dart` | `List<Suggestion> suggestForGap({required int gapMin, required List<Goal> goals, required List<Activity> activities, required DateTime weekStart})` |
| مواقيت الصلاة (ويب) | `TodayPage` (M2) | M2 نفسه `features/prayer/usePrayerTimes.ts` | داخلي |
| إشعار/تذكير | M5 يستدعي عند الحاجة (تذكير فكرة) | M4 `core/notifications/notification_service.dart` | `Future<void> scheduleReminder({required String id, required String title, required String body, required DateTime at})` و `Future<void> cancelReminder(String id)` |
| الهاتف: تهيئة | `app/bootstrap.dart` (المدير) | M4: `bootstrapRepos()`, `initNotifications()`, `startSyncEngine()`; M5: `initShareReceiver()`, `initGeofences()`, `initTripTracking()`, `initHealthSleepSync()` | `Future<void>` (و`startSyncEngine` مزامنة `void`) |
| الهاتف: إعادة التوجيه | `app/router.dart` | M4 `features/auth/auth_redirect.dart` | `String? authRedirect(BuildContext c, GoRouterState s)` |
| رحلات/أماكن → كيانات | M5 فقط يكتب `trips` و`places` على الهاتف؛ M3 يعرضها على الويب | — | — |

> الأعضاء لا يتواصلون: كل ما سبق **منفَّذ كـ stub يعمل** في نقطة الصفر، وكل عضو يستبدل الـ stub الذي يملكه بالتنفيذ الحقيقي بنفس التوقيع بالضبط.
